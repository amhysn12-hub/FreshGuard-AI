"""Fixed-mask banana time series and checkpoint inference, no training."""
from pathlib import Path
import numpy as np, cv2, csv
from PIL import Image
root=Path(__file__).resolve().parents[1]
out=root/'previews'/'mild'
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
    mid=rng.uniform(.23,.85,80).astype('f')
    mid[[19,36,60,40,13,56,22,79]]=1.18
    early=[6,18,35,4,37,43,42,54,2,70]
    mid[early+[10,17]]=rng.uniform(.22,.36,12)
    onset=np.full(80,2.,dtype='f')
    onset[early]=[.43,.68,.61,.73,.58,.69,.64,.72,.49,.65]
    onset[[10,17]]=.68
    y,x=np.where(pos)
    edge=cv2.distanceTransform(pos.astype('uint8'),cv2.DIST_L2,5)[pos]
    broad=noise(19)[pos]
    small=noise(4)[pos]
    grain=noise(1)[pos]
    freckles=cv2.GaussianBlur((rng.random((h,w))<.0026).astype('f'),(7,7),.92)[pos]*8
    mottled=noise(10)[pos]+.36*small+.22*grain
    tip=np.zeros(len(x),dtype='f')
    for i,cx,cy in [(10,780,345),(17,440,652)]:
        sel=idx==i
        tip[sel]=np.hypot(x[sel]-cx,y[sel]-cy)
    damage=np.isin(idx,[10,17])
    for sec in range(0,121,30):
        t=sec/120
        yellow=smooth(.5+(t-mid[idx]+.025*broad+.009*small-.062*np.exp(-edge/6))/.46)
        old=smooth((t-onset[idx])/.34)
        spots=smooth((mottled+.93*np.exp(-edge/6)+old*.68-1.31)*1.25)*old
        brown=np.clip(.75*spots+freckles*(old*.75+yellow*.09),0,1)
        rot=damage*smooth((t-.74)/.2)*smooth((31*smooth((t-.74)/.26)-tip+2*small+grain)/7)
        H=hue+yellow*(47+.24*(hue-72)-hue-3*old)
        H=H*(1-brown)+brown*27
        H=H*(1-rot)+rot*20
        S=np.clip(s+yellow*(.83-s)*.63-.25*brown-.38*rot,0,1)
        V=np.clip((v+.78*yellow*v*(1-v))*(1-.72*brown)*(1-.81*rot),0,1)
        if sec==120:
            print("Tip coverage",[(i,round(float(rot[idx==i].mean()),3)) for i in [10,17]])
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

