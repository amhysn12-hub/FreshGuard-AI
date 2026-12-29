from PIL import Image
from pathlib import Path
import cv2, numpy as np, csv
root=Path(__file__).resolve().parents[1]
out=root/'uneven'
def smooth(x):
    u=np.clip(x,0,1)
    return u*u*(3-2*u)
def frames():
    img=cv2.imread(str(out/'original.png'))
    masks=np.load(out/'instances.npz')['masks']
    hsv=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)
    H,S,V=cv2.split(hsv)
    green=(H>45)&(H<115)&(S>.28)&(V>.14)
    lab=np.zeros(H.shape,'uint16')
    best=np.zeros_like(H)
    for i,m in enumerate(masks,1):
        x,y,w,h=cv2.boundingRect(m.astype('uint8'))
        b=np.s_[y:y+h,x:x+w]
        d=cv2.distanceTransform(m[b].astype('uint8'),cv2.DIST_L2,5)
        take=(d>best[b])&green[b]
        lab[b][take]=i
        best[b][take]=d[take]
    _,ix=cv2.distanceTransformWithLabels((lab==0).astype('uint8'),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    table=np.zeros(ix.max()+1,dtype='uint16')
    table[ix[lab>0]]=lab[lab>0]
    lab[green]=table[ix[green]]
    cv2.imwrite(str(out/'labels.png'),lab)
    pos=lab>0
    y,x=np.where(pos)
    idx=lab[pos]
    hue,s,v=hsv[pos].T
    rng=np.random.default_rng(327)
    h,w=lab.shape
    def noise(n):
        return cv2.resize(rng.standard_normal((h//n,w//n)).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)[pos]
    n=len(masks)
    area=np.bincount(idx,minlength=n+1)
    print('tiny',np.where(area<400),flush=True)
    mean=np.bincount(idx,weights=hue,minlength=n+1)/np.maximum(1,area)
    tips=[3,67,20,19,9,35,38,86,2,14]
    order=np.argsort(mean[1:]+rng.normal(0,.85,n))+1
    order=np.array(tips+[i for i in order if i not in tips])
    # Interpolate transition times from the desired cumulative stage shares
    rank=np.zeros(n+1)
    rank[order]=(np.arange(n)+.5)/n
    def timeline(shares):
        return np.interp(rank,shares,[0,30,60,90,120,170]).astype('f')[idx]
    ripe=timeline([.25,.40,.60,.75,.85,1])
    old=timeline([0,.05,.15,.25,.35,1])
    rot=timeline([0,.0001,.01,.03,.05,1])
    tipdist=np.full(len(idx),500,dtype='f')
    for i in tips:
        sel=idx==i
        coords=np.stack((x[sel],y[sel]),1).astype('f')
        center,axes=cv2.PCACompute(coords,mean=None)
        axis=(coords-center)@axes[0]
        end=coords[axis>=np.percentile(axis,98)].mean(0)
        tipdist[sel]=np.linalg.norm(coords-end,axis=1)
    broad=noise(17)
    small=noise(4)
    grain=noise(1)
    patches=noise(10)+.36*small+.16*grain
    edge=np.exp(-best[pos]/5)
    freckles=cv2.GaussianBlur((rng.random((h,w))<.0025).astype('f'),(7,7),.92)[pos]*8
    alpha=cv2.GaussianBlur(pos.astype('f'),(5,5),.72)[pos]*smooth((s-.22)/.25)*smooth((v-.12)/.19)
    for sec in (0,30,60,90,120):
        yellow=smooth(.5+(sec-ripe)/44+.035*broad-.06*edge)*smooth(sec/36)
        aged=smooth(.5+(sec-old)/24)*smooth(sec/38)
        decay=smooth(.5+(sec-rot)/17)
        spots=smooth((patches+1.05*edge+.8*aged-1.31)*1.18)*aged
        brown=np.clip(.77*spots+freckles*(aged*.85+yellow*.08),0,1)
        dark=smooth((32*decay-tipdist+2*small+grain)/8)*decay
        H=hue+yellow*(47+.19*(hue-75)-hue-2*aged)
        H=H*(1-brown)+brown*27
        H=H*(1-dark)+dark*19
        S=np.clip(s+yellow*(.84-s)*.72-.23*brown-.35*dark,0,1)
        V=np.clip((v+.74*yellow*v*(1-v))*(1-.73*brown)*(1-.83*dark),0,1)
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
    masks=np.load(out/'instances.npz')['masks']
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

