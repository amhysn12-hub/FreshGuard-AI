"""Read fixed banana masks and approved frames. Write aggregate results only.
Optional stdin JSON: three groups, each containing visually reviewed final-frame
indices (1-based) for green, yellow, spotted and dark-tip appearances.
These are qualitative checks, not validated labels of physiological status.
"""
from pathlib import Path
import sys,json,csv,time,os
from collections import OrderedDict
import numpy as np,cv2,psutil,torch
from torch import nn
from torchvision import models
from PIL import Image
out=Path(__file__).resolve().parent
root=out.parent
dev='cuda' if torch.cuda.is_available() else 'cpu'
review=json.load(sys.stdin) if '--review' in sys.argv else None
ck=torch.load((root.parent/'transfer_checkpoints/mobilenet_v3_large_best.pth' if (root.parent/'transfer_checkpoints/mobilenet_v3_large_best.pth').exists() else root.parents[3]/'banana/transfer_checkpoints/mobilenet_v3_large_best.pth'),map_location='cpu',weights_only=True)
assert list(ck['classes'])==['overripe','ripe','rotten','unripe'] and ck['image_size']==128
net=models.mobilenet_v3_large(weights=None)
net.classifier=nn.Identity()
model=nn.Sequential(OrderedDict(adapter=nn.Conv2d(3,3,1),backbone=net,head=nn.Linear(960,4)))
model.load_state_dict(ck['state'],strict=True)
model.to(dev).eval()
mean=torch.tensor(ck['mean'],device=dev)[None,:,None,None]
std=torch.tensor(ck['std'],device=dev)[None,:,None,None]
def infer(batch):
    x=torch.from_numpy(batch).to(dev).permute(0,3,1,2).float()/255
    return model((x-mean)/std).softmax(1).cpu().numpy()
def profile(m,c,im):
    boxes=[]; flags=[]
    h,s,v=cv2.split(cv2.cvtColor(im,cv2.COLOR_BGR2HSV))
    peel=(h>=21)&(h<=60)&(s>=65)&(v>=40)
    for b in m:
        x,y,w,l=cv2.boundingRect(b.astype('uint8'))
        boxes.append(np.s_[y:y+l,x:x+w])
    for j in np.argsort(-c):
        r=boxes[j]; b=m[j][r]; n=b.sum()
        if any((m[k][r]&b).sum()>.55*min(n,area) for k,area in flags):continue
        flags.append((j,n))
    duplicate=~np.isin(np.arange(len(m)),[j for j,n in flags])
    weak=[]
    for j,r in enumerate(boxes):
        b=m[j][r]
        stats=cv2.connectedComponentsWithStats(b.astype('uint8'))[2][1:,4]
        weak.append(b.sum()<1000 or c[j]<.35 or peel[r][b].mean()<.55 or stats.max()<.85*b.sum())
    return boxes,duplicate,np.array(weak)&~duplicate
def prepare(im,r,b,size,bg):
    piece=im[r].copy()
    if bg==-2:
        mask=b[r].astype('uint8')
        n,labels,stats,_=cv2.connectedComponentsWithStats(mask)
        mask=(labels==(1+stats[1:,4].argmax())).astype('uint8')
        xx,yy,ww,hh=cv2.boundingRect(mask)
        mask=mask[yy:yy+hh,xx:xx+ww]
        piece=piece[yy:yy+hh,xx:xx+ww]
        blend=cv2.GaussianBlur(mask.astype('f'),(5,5),.85)[...,None]
        piece=np.rint(piece*blend+245*(1-blend)).astype('uint8')
    elif bg>=0:piece[~b[r]]=bg
    pic=Image.fromarray(piece[:,:,::-1])
    w,h=[max(1,round(d*size/max(pic.size))) for d in pic.size]
    canvas=Image.new('RGB',(size,size),(128,)*3)
    canvas.paste(pic.resize((w,h),Image.Resampling.LANCZOS),((size-w)//2,(size-h)//2))
    return np.asarray(canvas)
def save(name,rows):
    with open(out/name,'w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys());w.writeheader();w.writerows(rows)
counts=[];bench=[];checks=[];filtering=[]
order=[3,1,0,2]
print(dev,torch.cuda.get_device_name() if dev=='cuda' else '',flush=True)
@torch.inference_mode()
def run():
    for i,folder in enumerate(['masks','uneven','emergency/v3']):
        data=np.load(root/folder/'instances.npz')
        m,c=data['masks'],data['confidence']
        path=sorted(p for p in (root/'videos/protected').iterdir() if p.is_dir())[i]
        frames=[cv2.imread(str(path/f'frame_{s:03}.png')) for s in range(0,121,30)]
        boxes,dup,weak=profile(m,c,frames[0])
        valid=~(dup|weak)
        filtering.append(dict(scene=i+1,raw=len(c),overlap=int(dup.sum()),questionable=int(weak.sum()),usable=int(valid.sum())))
        print(filtering[-1],flush=True)
        for method,size,bg in [('baseline',128,180),('gray',128,128),('white',128,245),('context',128,-1),('gray160',160,128),('gray224',224,128),('white96',96,245),('white112',112,245),('white160',160,245),('softwhite',128,-2),('dark',128,45)]:
            infer(np.zeros((16,size,size,3),np.uint8))
            if dev=='cuda':torch.cuda.reset_peak_memory_stats()
            times=[];nettimes=[]; probs=[]
            for t,im in enumerate(frames):
                start=time.perf_counter()
                batch=np.stack([prepare(im,r,b,size,bg) for r,b in zip(boxes,m)])
                s=time.perf_counter()
                p=np.vstack([infer(batch[j:j+16]) for j in range(0,len(m),16)])[:,order]
                assert np.isfinite(p).all() and np.allclose(p.sum(1),1)
                end=time.perf_counter()
                times.append(round(1000*(end-start),1));nettimes.append(round(1000*(end-s),1))
                probs.append(p)
                for threshold in [-1,0,.6,.7,.8]:
                    keep=np.ones(len(c),bool) if threshold<0 else valid&(p.max(1)>=threshold)
                    nums=np.bincount(p[keep].argmax(1),minlength=4)
                    counts.append(dict(scene=i+1,second=t*30,method=method,threshold=threshold,raw=len(c),excluded_duplicates=0 if threshold<0 else dup.sum(),uncertain=0 if threshold<0 else (~keep&~dup).sum(),green=nums[0],yellow=nums[1],overripe=nums[2],rotten=nums[3]))
            bench.append(dict(scene=i+1,method=method,device=dev,median_ms=np.median(times),max_ms=max(times),inference_median_ms=np.median(nettimes),torch_peak_MiB=round(torch.cuda.max_memory_allocated()/2**20,1) if dev=='cuda' else '',rss_MiB=round(psutil.Process().memory_info().rss/2**20,1)))
            if review:
                for k,ids in enumerate(review[i]):
                    if not ids:continue
                    a=np.array(ids)-1
                    for thr in [-1,0,.6,.7,.8]:
                        keep=np.ones(len(a),bool) if thr<0 else valid[a]&(p[a].max(1)>=thr)
                        v=np.bincount(p[a][keep].argmax(1),minlength=4)
                        checks.append(dict(scene=i+1,method=method,threshold=thr,appearance=['green','yellow','spots','dark_tip'][k],sample=len(a),kept=keep.sum(),green=v[0],yellow=v[1],overripe=v[2],rotten=v[3]))
            print(method,bench[-1]['median_ms'],flush=True)
        del m
    for name,rows in [('counts.csv',counts),('timing.csv',bench),('filters.csv',filtering),('visual_checks.csv',checks)]:
        if rows:save(name,rows)
if __name__=='__main__':run()
