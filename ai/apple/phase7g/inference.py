import os,sys,hashlib,csv,collections,importlib,json
from pathlib import Path
D=Path(__file__).resolve().parent
A=D.parent
if not (A/'saved_models/transfer/yolo26n_cls_best.pth').is_file() and (D.parents[3]/'apple/saved_models/transfer/yolo26n_cls_best.pth').is_file():
 A=D.parents[3]/'apple'
if not __package__:
 os.environ.update(YOLO_CONFIG_DIR=str(D/'runtime'),YOLO_AUTOINSTALL='false',YOLO_OFFLINE='true',MPLCONFIGDIR=str(D/'runtime'))
import torch,numpy as np
from PIL import Image,ImageDraw,ImageFont
from ultralytics import YOLO
from ultralytics.nn.tasks import ClassificationModel
from torch import nn
if not __package__:torch.set_num_threads(4)
dev='cuda' if torch.cuda.is_available() else 'cpu'
if not __package__:print(dev,flush=True)
path=D.parent/'experiment_7b/apple_seg_best.pt'
if hashlib.sha256(path.read_bytes()).hexdigest()!='6ec9c6ebcc5b1d82c0c450be861caa5dbefb5b96a986bbdd75937af86e869ec1':
 raise ValueError('invalid apple segmenter')
allowed=[set,nn.SiLU,nn.BatchNorm2d,nn.ModuleList,nn.Sequential,nn.Conv2d,nn.ConvTranspose2d,nn.Identity,nn.MaxPool2d,nn.Upsample]
for mod,names in [('modules.block','Attention Bottleneck C2PSA C3k C3k2 PSABlock Proto26 SPPF'),('modules.conv','Concat Conv DWConv'),('modules.head','Segment26'),('tasks','SegmentationModel')]:
 m=importlib.import_module('ultralytics.nn.'+mod)
 allowed.extend(getattr(m,n) for n in names.split())
with torch.serialization.safe_globals(allowed):
 ck=torch.load(path,weights_only=True,map_location='cpu')
if ck['model'].names!={0:'apple'}:raise ValueError('invalid segmentation labels')
if not __package__:print(ck.get('version'),ck['model'].names,flush=True)
seg=YOLO('yolo26n-seg.yaml',task='segment')
seg.model=ck['model'].float().eval()
seg.model.args={**seg.model.args,'task':'segment'}
seg.overrides={'task':'segment','model':str(path)}
seg.model.pt_path=str(path)
state=torch.load(A/'saved_models/transfer/yolo26n_cls_best.pth',map_location='cpu',weights_only=True)
labels=state['classes']
if not __package__:print(labels,state['normalized'],flush=True)
if state['image_size']!=224 or state['normalized']:raise ValueError('invalid classifier format')
class Classifier(nn.Module):
 def __init__(self):
  super().__init__()
  self.backbone=YOLO('yolo26n-cls.yaml',task='classify').model
  last=self.backbone.model[-1]
  self.head=nn.Linear(last.linear.in_features,4)
  last.linear=nn.Identity()
  last.export=False
  self.adapter=nn.Conv2d(3,3,1)
 def forward(self,x):
  return self.head(self.backbone(self.adapter(x))[1])
clf=Classifier()
clf.load_state_dict(state['state'],strict=True)
clf.to(dev).eval()
@torch.inference_mode()
def classify(ims):
 a=np.stack([np.asarray(im.resize((224,224),Image.Resampling.BILINEAR)) for im in ims])
 probs=clf(torch.from_numpy(a).to(dev).permute(0,3,1,2).float()/255).softmax(1).cpu()
 return [(labels[int(v.argmax())],round(float(v.max()),5)) for v in probs]
def masks(im):
 r=seg.predict(im,imgsz=640,conf=threshold,retina_masks=True,device=dev,verbose=False,save=False)[0]
 if r.masks is None:return []
 out=[]
 for binary,sc in zip(r.masks.data.cpu().numpy(),r.boxes.conf.tolist()):
  mask=Image.fromarray((binary>.5).astype('uint8')*255)
  box=mask.getbbox()
  if not box: continue
  patch=im.crop(box)
  white=Image.new('RGB',patch.size,'white')
  white.paste(patch,mask=mask.crop(box))
  out.append((int(np.count_nonzero(binary)),sc,white,patch,mask))
 return sorted(out,key=lambda e:-e[0])
import cv2
threshold=.15
def detect(im, tiles):
 rs=[]
 for j,rect in enumerate(tiles):
  dx,dy=rect[:2]
  kept=[]
  for area,s,w,_,mask in sorted(masks(im.crop(rect)),key=lambda e:-e[1]):
   a=np.asarray(mask)
   c=max(cv2.findContours(a,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE)[0],key=cv2.contourArea)
   x,y,b,h=cv2.boundingRect(c)
   ar=cv2.contourArea(c)
   why='ok'
   if area<2500:why='small'
   elif min(b,h)/max(b,h)<.45 or ar/max(cv2.contourArea(cv2.convexHull(c)),1)<.65 or 4*np.pi*ar/max(cv2.arcLength(c,True)**2,1)<.30:why='shape'
   elif any(cv2.countNonZero(cv2.bitwise_and(a,m))/min(area,z)>.65 for m,z in kept):why='dup'
   if why=='ok':kept.append((a,area))
   hits=[]
   rs.append((j,w,a,why,hits,(dx+x+b//2,dy+y+h//2),s))

 return rs

