"""Fixed-mask banana time series and checkpoint inference, no training."""
from pathlib import Path
import numpy as np, cv2, csv
from PIL import Image
root=Path(__file__).resolve().parents[1]
out=root/'previews'/'mixed'
def smooth(x):
    u=np.clip(x,0,1)
    return u*u*(3-2*u)
def frames():
    img=cv2.imread(str(root/'input/banana_original.png'))
    lab=cv2.imread(str(root/'masks/peel_labels.png'),-1)
    h,w=lab.shape
    rng=np.random.default_rng(218)
    def noise(n):
        return cv2.resize(rng.standard_normal((h//n,w//n)).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)
    # Share timing across strongly overlapping detections without changing original masks
    lab[lab==75]=66
    lab[lab==78]=72
    pos=lab>0
    idx=lab[pos]
    hsv=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)
    hue,s,v=hsv[pos].T
    alpha=(cv2.GaussianBlur(pos.astype('f'),(5,5),.78)[pos]*smooth((s-.14)/.26)*smooth((v-.08)/.17))
    rate=rng.uniform(.87,3.95,80).astype('f')
    rate[::11]*=.58
    start=rng.uniform(-.40,.27,80).astype('f')
    broad=noise(22)[pos]
    small=noise(5)[pos]
    grain=noise(1)[pos]
    mottled=.72*noise(11)[pos]+.37*small+.22*noise(2)[pos]+.11*grain
    freckles=cv2.GaussianBlur((rng.random((h,w))<.003).astype('f'),(9,9),1.18)[pos]*14
    lesions=1.1*noise(30)[pos]+.38*broad+.18*small+.11*grain
    for sec in range(0,121,30):
        age=(start+rate*(sec/120))[idx]+.045*broad+.013*small
        yellow=smooth((age-.1)/.93)
        old=smooth((age-1.32)/1.01)
        decay=smooth((age-2.42)/1.02)
        spots=smooth((mottled+old*1.85-1.83)*1.6)*old
        rot=smooth((lesions+decay*2.7-2.5)*2)*decay
        brown=np.maximum(spots*.92,np.minimum(1,freckles)*old)
        H=hue+yellow*(46+.23*(hue-72)-hue-6*old-6*decay)
        H=H*(1-brown)+brown*28
        H=H*(1-rot)+rot*19
        S=np.clip(s+yellow*(.83-s)*.63-.28*brown-.32*rot,0,1)
        V=np.clip((v+.8*yellow*v*(1-v))*(1-.67*brown)*(1-.84*rot),0,1)
        color=cv2.cvtColor(np.stack([H,S,V],1).reshape(-1,1,3).astype('f'),cv2.COLOR_HSV2BGR)[:,0]*255
        frame=img.copy()
        frame[pos]=np.clip(np.rint(img[pos]+alpha[:,None]*(color-img[pos])),0,255).astype('uint8')
        if sec==0:frame=img.copy()
        assert np.array_equal(frame[~pos],img[~pos])
        yield sec,frame

def classify():
    import torch
    from torchvision import models,transforms
    from torch import nn
    from collections import OrderedDict,Counter
    path=(root.parent/'transfer_checkpoints/mobilenet_v3_large_best.pth' if (root.parent/'transfer_checkpoints/mobilenet_v3_large_best.pth').exists() else root.parents[3]/'banana/transfer_checkpoints/mobilenet_v3_large_best.pth')
    ck=torch.load(path,map_location='cpu',weights_only=True)
    names=ck['classes']
    size=ck['image_size']
    print(names,size)
    net=models.mobilenet_v3_large(weights=None)
    net.classifier=nn.Identity()
    model=nn.Sequential(OrderedDict(adapter=nn.Conv2d(3,3,1),backbone=net,head=nn.Linear(960,4)))
    model.load_state_dict(ck['state'],strict=True)
    device='cuda' if torch.cuda.is_available() else 'cpu'
    model.eval().to(device)
    prep=transforms.Compose([transforms.ToTensor(),transforms.Normalize(ck['mean'],ck['std'])])
    masks=np.load(root/'masks/instances.npz')['masks']
    boxes=[cv2.boundingRect(m.astype('uint8')) for m in masks]
    def crop(im,m,box):
        x,y,w,h=box
        patch=im[y:y+h,x:x+w].copy()
        patch[~m[y:y+h,x:x+w]]=180
        pic=Image.fromarray(patch[:,:,::-1])
        W,H=[max(1,round(d*size/max(w,h))) for d in (w,h)]
        canvas=Image.new('RGB',(size,size),(128,)*3)
        canvas.paste(pic.resize((W,H),Image.Resampling.LANCZOS),((size-W)//2,(size-H)//2))
        return prep(canvas)
    with torch.inference_mode(),open(out/'predictions.csv','w',newline='') as f:
        writer=csv.writer(f)
        writer.writerow(['second','mask','prediction','confidence',*names])
        for sec in range(0,121,30):
            im=cv2.imread(str(out/f'frame_{sec:03d}.png'))
            batch=torch.stack([crop(im,m,b) for m,b in zip(masks,boxes)])
            probs=torch.cat([model(x.to(device)).softmax(1).cpu() for x in batch.split(16)]).numpy()
            assert np.isfinite(probs).all()
            print(sec,Counter(names[i] for i in probs.argmax(1)),(probs.max(1)<.7).sum())
            for i,p in enumerate(probs,1):
                writer.writerow([sec,i,names[p.argmax()],p.max(),*p])
if __name__=='__main__':
    out.mkdir(exist_ok=True)
    for sec,img in frames():
        assert cv2.imwrite(str(out/f'frame_{sec:03d}.png'),img)
    classify()

