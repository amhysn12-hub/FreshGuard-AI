"""Produce only still previews of the simulated ripening time lapse."""
from pathlib import Path
import os
import zipfile
import cv2
import numpy as np

root = Path(__file__).resolve().parents[1]
os.chdir(root)
os.environ.update(YOLO_CONFIG_DIR=str(root/'scripts'), YOLO_AUTOINSTALL='false', YOLO_OFFLINE='true')
im = cv2.imread('input/banana_original.png')
height, width = im.shape[:2]
h,s,v = cv2.split(cv2.cvtColor(im,cv2.COLOR_BGR2HSV))
green = (s>75)&(v>48)&(h>23)&(h<56)
green[750:] = False
green[:107] = False
green[385:414] = False

def infer():
    from ultralytics import YOLO
    import torch
    path='weights/banana_seg_best.pt'
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None
    model=YOLO(path,task='segment')
    print(model.names,model.task,flush=True)
    assert model.task=='segment'
    result=model.predict(im, imgsz=1024,conf=0.22,device=0 if torch.cuda.is_available() else 'cpu',
                         retina_masks=True,save=False,verbose=False)[0]
    masks=result.masks.data.cpu().numpy().astype(bool)
    print('masks',len(masks),'green coverage', (masks.any(0)&green).sum()/green.sum())
    print('areas',masks.sum((1,2)))
    np.savez_compressed('masks/instances.npz',masks=masks,confidence=result.boxes.conf.cpu().numpy())

if not Path('masks/instances.npz').exists():
    infer()

def smooth(x):
    u=np.clip(x,0,1)
    return u*u*(3-2*u)

def noise(size):
    return cv2.resize(rng.standard_normal((height//size,width//size)).astype('f'),
                      (width,height),interpolation=cv2.INTER_CUBIC)

rng=np.random.default_rng(36)
masks=np.load('masks/instances.npz')['masks']
labels=np.zeros_like(h,dtype=np.uint16)
best=np.zeros_like(h,dtype='f')
for i,mask in enumerate(masks,1):
    if (mask&green).sum()<300:continue
    dist=cv2.distanceTransform(mask.astype('uint8'),cv2.DIST_L2,5)
    take=(dist>best)&green
    labels[take]=i
    best[take]=dist[take]
# Complete small gaps in the masks only on connected green peel.
count,comp,stats,_=cv2.connectedComponentsWithStats(green.astype('uint8'))
for j in range(1,count):
    x,y,w,l,area=stats[j]
    if area<70:continue
    view=labels[y:y+l,x:x+w]
    inside=comp[y:y+l,x:x+w]==j
    seeds=inside&(view>0)
    if seeds.any():
        _,ix=cv2.distanceTransformWithLabels((~seeds).astype('uint8'),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
        table=np.zeros(ix.max()+1,dtype=np.uint16)
        table[ix[seeds]]=view[seeds]
        view[inside]=table[ix[inside]]
print('regions',len(np.unique(labels))-1,'coverage',np.mean(labels[green]>0))
cv2.imwrite('masks/peel_labels.png',labels)
alpha=cv2.GaussianBlur((labels>0).astype('f'),(5,5),0.8)
alpha*=smooth((s.astype('f')-38)/60)*smooth((v.astype('f')-24)/46)
alpha[labels==0]=0
phase=rng.uniform(-0.16,0.16,len(masks)+1).astype('f')[labels]
target=rng.uniform(22.7,25.1,len(masks)+1).astype('f')[labels]
surface=noise(26)*0.04+noise(6)*0.012
delay=0.13*np.exp(-best/9)
speckles=cv2.GaussianBlur((rng.random(h.shape)<0.00055).astype('f'),(9,9),1.15)
speckles=np.minimum(1,speckles*7)*rng.uniform(0,1,len(masks)+1)[labels]
base=cv2.cvtColor(im.astype('f')/255,cv2.COLOR_BGR2HSV)
for sec in [0,30,60,90,120]:
    t=sec/120
    amount=smooth((t+phase+surface-delay)*1.13)
    factor=smooth(t/0.29)*amount
    late=smooth((t-0.72)/0.28)
    factor+=late*(1-factor)*0.94
    tint=base.copy()
    hue=target*2+(base[:,:,0]-72)*0.30+surface*14
    tint[:,:,0]=base[:,:,0]+factor*(hue-base[:,:,0])
    tint[:,:,1]=np.clip(base[:,:,1]*(1-0.11*factor)+0.048*factor,0,1)
    tint[:,:,2]=np.clip(base[:,:,2]+factor*0.62*base[:,:,2]*(1-base[:,:,2]),0,1)
    rgb=cv2.cvtColor(tint,cv2.COLOR_HSV2BGR)
    rgb*=1-speckles[:,:,None]*late*0.74
    out=np.rint(np.clip(im+(rgb*255-im)*alpha[:,:,None],0,255)).astype('uint8')
    if sec==0:out=im.copy()
    assert np.array_equal(out[labels==0],im[labels==0])
    assert cv2.imwrite(f'previews/frame_{sec:03d}.png',out)
