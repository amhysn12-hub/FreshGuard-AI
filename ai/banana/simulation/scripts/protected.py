"""Scripted cold-chain scenarios. Temperatures and shares are illustrative, not measured."""
from pathlib import Path
import numpy as np, cv2, csv, subprocess,sys
from PIL import Image
root=Path(__file__).resolve().parents[1]
cv2.setNumThreads(3)
ff=r'C:\Program Files\Webots\msys64\mingw64\bin\ffmpeg.exe'
def setup(i):
    global folder,out,dest
    folder=root/['masks','uneven','emergency/v3'][i]
    out=root/'videos'/'protected'/['01_preventive','02_adaptive','03_emergency'][i]
    out.mkdir(parents=True,exist_ok=True)
    dest=out/('banana_'+out.name+'.mp4')
def sm(x):
    x=np.clip(x,0,1)
    return x*x*(3-2*x)
def prepare(i):
    img=cv2.imread(str(folder/'original.png' if i else root/'input/banana_original.png'))
    h,w=img.shape[:2]
    hsv=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)
    if i<2:
        lab=cv2.imread(str(folder/('labels.png' if i else 'peel_labels.png')),-1)
        if i==0:
            lab[lab==75]=66
            lab[lab==78]=72
    else:
        H,S,V=cv2.split(hsv)
        peel=(H>=52)&(H<116)&(S>.295)&(V>.175)
        peel[:35]=False;peel[810:]=False
        lab=np.zeros((h,w),np.uint16)
        best=np.zeros((h,w),'f')
        for j,b in enumerate(np.load(folder/'instances.npz')['masks'],1):
            if j==111:continue
            x,y,W,L=cv2.boundingRect(b.astype('uint8'))
            r=np.s_[y:y+L,x:x+W]
            d=cv2.distanceTransform(np.pad(b[r].astype('uint8'),1),2,5)[1:-1,1:-1]
            take=peel[r]&(d>best[r])
            lab[r][take]=j
            best[r][take]=d[take]
        _,comp,stats,_=cv2.connectedComponentsWithStats((peel&(lab==0)).astype('uint8'))
        for k,j in enumerate(np.where(stats[1:,4]>2000)[0]+1,113):
            lab[comp==j]=k
        dist,ix=cv2.distanceTransformWithLabels((lab==0).astype('uint8'),2,5,labelType=cv2.DIST_LABEL_PIXEL)
        table=np.zeros(ix.max()+1,np.uint16)
        table[ix[lab>0]]=lab[lab>0]
        fill=peel&(dist<9)
        lab[fill]=table[ix[fill]]
        cv2.imwrite(str(out/'render_only.png'),lab)
    pos=lab>0
    y,x=np.where(pos)
    idx=lab[pos]
    hue,s,v=hsv[pos].T
    rng=np.random.default_rng(653+i)
    def noise(n):
        return cv2.resize(rng.standard_normal((h//n,w//n)).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)[pos]
    area=np.bincount(idx)
    ids=np.where(area>0)[0]
    score=np.bincount(idx,weights=hue)/np.maximum(1,area)+rng.normal(0,1.35,len(area))
    order=ids[np.argsort(score[ids])]
    # Let well exposed fruit show the limited tip lesions.
    early=order[:int(.30*len(ids))]
    chosen=early[area[early]>4000][:4]
    order=np.r_[chosen,order[~np.isin(order,chosen)]]
    ranks=np.zeros(len(area),'f')
    ranks[order]=(np.arange(len(ids))+.5)/len(ids)
    rank=ranks[idx]
    tip=np.full(len(idx),500,'f')
    for k in order[:7]:
        sel=idx==k
        coords=np.stack((x[sel],y[sel]),1).astype('f')
        center,axes=cv2.PCACompute(coords,mean=None)
        axis=(coords-center)@axes[0]
        end=coords[axis>=np.percentile(axis,98)].mean(0)
        tip[sel]=np.linalg.norm(coords-end,axis=1)
    alpha=cv2.GaussianBlur(pos.astype('f'),(5,5),.75)[pos]*sm((s-.15)/.25)*sm((v-.09)/.18)
    broad=noise(18);fine=noise(3)
    patches=noise(10)+.34*fine+.16*noise(1)
    freckles=cv2.GaussianBlur((rng.random((h,w))<.002).astype('f'),(7,7),.94)[pos]*8
    # Cumulative thresholds at 18-hour intervals, not classifier predictions.
    traj=np.array([[[0,2,5,8,10],[0]*5,[0]*5],
                   [[25,35,45,50,53],[0,2,5,7,9],[0,0,1,1,2]],
                   [[30,38,57,64,67],[0,2,9,13,15],[0,0,1,2,3]]][i],float)/100
    temps=[[[0,30,60,90,120],[15,14.2,14,13.9,13.8],[14,14,13.8,13.8,13.8]],
           [[0,30,60,90,120],[16,15,14.2,13.7,13.5],[14,13.8,13.5,13.5,13.5]],
           [[0,20,30,40,60,80,100,120],[14,16,18,19,16,14.2,13.6,13.5],[14,14,13.5,13.5,13.5,13.5,13.5,13.5]]][i]
    with open(out/'scenario.csv','w',newline='') as f:
        writer=csv.writer(f)
        writer.writerow(['second','hours','simulated_air_C','target_C','visual_unripe_pct','visual_ripe_pct','visual_overripe_pct','visual_rotten_pct'])
        for t in range(121):
            r,o,d=[np.interp(t,[0,30,60,90,120],row) for row in traj]
            writer.writerow([t,round(.6*t,1),round(np.interp(t,*temps[:2]),3),temps[2][np.searchsorted(temps[0],t,'right')-1],*[round(z*100,3) for z in (1-r,r-o,o-d,d)]])
    def render(t):
        if t==0:return img
        r,o,d=[np.interp(t,[0,30,60,90,120],row).astype('f') for row in traj]
        speed=sm(t/(46 if i==2 else 38))
        yellow=sm(.5+(r-rank)/(.085 if not i else .13)+.035*broad)*speed
        aging=sm(.5+(o-rank)/.036)*sm(t/33) if i else 0
        damage=sm(.5+(d-rank)/.009)*sm((t-30)/25) if i else 0
        spot=sm((patches+.72*aging-1.16)*1.22)*aging
        brown=np.clip(.79*spot+freckles*(.8*aging+.04*yellow),0,1)
        dark=sm((32*damage-tip+fine*2)/7)*damage
        light=sm(t/135)*(.16 if not i else .11)*(1-yellow)
        H=hue+(yellow+light)*(47+.19*(hue-75)-hue-2*aging)
        H=H*(1-brown)+brown*27
        H=H*(1-dark)+dark*20
        S=np.clip(s+yellow*(.835-s)*.7-.24*brown-.35*dark,0,1)
        V=np.clip((v+(.76*yellow+light)*v*(1-v))*(1-.73*brown)*(1-.84*dark),0,1)
        color=cv2.cvtColor(np.stack([H,S,V],1).reshape(-1,1,3).astype('f'),cv2.COLOR_HSV2BGR)[:,0]*255
        frame=img.copy()
        frame[pos]=np.clip(np.rint(img[pos]+alpha[:,None]*(color-img[pos])),0,255).astype('uint8')
        return frame
    return render

def export(i):
    render=prepare(i)
    assert not dest.exists()
    stream=subprocess.Popen([ff,'-n','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s','1672x941','-r','30','-i','pipe:0','-vf','scale=1920:1080:flags=bicubic:out_color_matrix=bt709,format=yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-threads','5','-preset','veryfast','-crf','15','-g','60','-movflags','+faststart','-an',str(dest)],stdin=subprocess.PIPE)
    try:
        for sec in range(121):
            frame=cv2.imread(str(out/f'frame_{sec:03d}.png')) if sec%30==0 else render(sec)
            if sec:
                for j in range(30):
                    a=j/(29 if sec==120 else 30)
                    stream.stdin.write(memoryview(cv2.addWeighted(prev,1-a,frame,a,0)).cast('B'))
            prev=frame
            if sec%30==0:print(dest.name,sec,flush=True)
    finally:
        stream.stdin.close()
        status=stream.wait()
    assert status==0
    cap=cv2.VideoCapture(str(dest))
    assert cap.isOpened() and cap.get(5)==30 and cap.get(7)==3600
    n=0
    while cap.grab():
        if n in [0,900,1800,2700,3599]:
            ok,b=cap.retrieve()
            assert ok and b.shape==(1080,1920,3)
            ref=cv2.resize(cv2.imread(str(out/f'frame_{round(n/30):03d}.png')),(1920,1080),interpolation=cv2.INTER_CUBIC)
            err=np.mean(cv2.absdiff(ref,b))
            print('decoded',n,round(err,3),flush=True)
            assert err<6
        n+=1
    cap.release()
    assert n==3600
    print('verified',n,dest.stat().st_size,flush=True)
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
    masks=np.load(folder/'instances.npz')['masks']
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
    for i in [2,0,1]:
        setup(i)
        if sys.argv[1]=='preview':
            render=prepare(i)
            for sec in range(0,121,30):
                assert cv2.imwrite(str(out/f'frame_{sec:03d}.png'),render(sec))
            print('ready',out.name,flush=True)
            del render
        elif sys.argv[1]=='export':export(i)
        elif sys.argv[1]=='classify':
            print(out.name,flush=True)
            classify()

