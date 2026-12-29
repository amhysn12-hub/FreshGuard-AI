import os,sys,hashlib,csv,collections,importlib,json
from pathlib import Path
D=Path(__file__).resolve().parent
A=D.parent
if not (A/'saved_models/transfer/yolo26n_cls_best.pth').is_file() and (D.parents[3]/'apple/saved_models/transfer/yolo26n_cls_best.pth').is_file():
 A=D.parents[3]/'apple'
os.environ.update(YOLO_CONFIG_DIR=str(D/'runtime'),YOLO_AUTOINSTALL='false',YOLO_OFFLINE='true',MPLCONFIGDIR=str(D/'runtime'))
import torch,numpy as np
from PIL import Image,ImageDraw,ImageFont
from ultralytics import YOLO
from ultralytics.nn.tasks import ClassificationModel
from torch import nn
torch.set_num_threads(4)
dev='cuda' if torch.cuda.is_available() else 'cpu'
print(dev,flush=True)
path=D/'apple_seg_best.pt'
assert hashlib.sha256(path.read_bytes()).hexdigest()=='6ec9c6ebcc5b1d82c0c450be861caa5dbefb5b96a986bbdd75937af86e869ec1'
allowed=[set,nn.SiLU,nn.BatchNorm2d,nn.ModuleList,nn.Sequential,nn.Conv2d,nn.ConvTranspose2d,nn.Identity,nn.MaxPool2d,nn.Upsample]
for mod,names in [('modules.block','Attention Bottleneck C2PSA C3k C3k2 PSABlock Proto26 SPPF'),('modules.conv','Concat Conv DWConv'),('modules.head','Segment26'),('tasks','SegmentationModel')]:
 m=importlib.import_module('ultralytics.nn.'+mod)
 allowed.extend(getattr(m,n) for n in names.split())
with torch.serialization.safe_globals(allowed):
 ck=torch.load(path,weights_only=True,map_location='cpu')
assert ck['model'].names=={0:'apple'}
print(ck.get('version'),ck['model'].names,flush=True)
seg=YOLO('yolo26n-seg.yaml',task='segment')
seg.model=ck['model'].float().eval()
seg.model.args={**seg.model.args,'task':'segment'}
seg.overrides={'task':'segment','model':str(path)}
seg.model.pt_path=str(path)
state=torch.load(A/'saved_models/transfer/yolo26n_cls_best.pth',map_location='cpu',weights_only=True)
labels=state['classes']
print(labels,state['normalized'],flush=True)
assert state['image_size']==224 and not state['normalized']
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
 r=seg.predict(im,imgsz=640,conf=.25,retina_masks=True,device=dev,verbose=False,save=False)[0]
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
rows=[]
instances=[]
examples={}
for p in sorted((A/'Resized_224/test').glob('*/*.png')):
 truth=p.parent.name
 im=Image.open(p).convert('RGB')
 results=masks(im)
 for j,((pixels,det,white,crop,mask),(label,prob)) in enumerate(zip(results,classify([v[2] for v in results]) if results else [])):
  instances.append(dict(source=p.name,rank=j+1,pixels=pixels,confidence=det,label=label,probability=prob))
 item=dict(source=p.name,truth=truth,masks=len(results),seg_conf=None)
 ims=[im]
 if results:
  area,score,w,rect,alpha=results[0]
  ims.extend([w,rect])
  item['seg_conf']=round(score,4)
 for key,(name,prob) in zip(['original','white','box'],classify(ims)):
  item[key]=name
  item[key+'_conf']=prob
 rows.append(item)
 if results and (truth not in examples or item['white']!=truth):
  overlay=Image.composite(Image.blend(im,Image.new('RGB',im.size,'teal'),.32),im,alpha)
  examples[truth]=[im,overlay,w,rect],item
 if len(rows)%20==0:print(len(rows),flush=True)
with open(D/'instances.csv','w',newline='') as f:
 writer=csv.DictWriter(f,fieldnames=list(instances[0]))
 writer.writeheader()
 writer.writerows(instances)
print(len(instances),collections.Counter(r['label'] for r in instances))
with open(D/'metrics.csv','w',newline='') as f:
 writer=csv.DictWriter(f,fieldnames=list(dict.fromkeys(k for row in rows for k in row)))
 writer.writeheader()
 writer.writerows(rows)
print(collections.Counter(r['masks'] for r in rows))
for l in labels:
 group=[r for r in rows if r['truth']==l]
 print(l,len(group),sum(bool(r['masks']) for r in group),*[sum(r.get(k)==l for r in group) for k in ['original','white','box']])
sheet=Image.new('RGB',(4*232,4*275),'#102032')
draw=ImageDraw.Draw(sheet)
font=ImageFont.truetype('arial.ttf',16)
for i,(l,(ims,item)) in enumerate(examples.items()):
 for j,(im,caption) in enumerate(zip(ims,[l,'Mask %.1f%%'%(100*item['seg_conf']),item['white'],item['box']])):
  x,y=232*j,275*i
  sheet.paste(im.resize((224,224)),(x+4,y+24))
  draw.text((x+5,y+3),['Reference','Segmentation','White background','Bounding box'][j],font=font,fill='#6de6d1')
  draw.text((x+5,y+251),caption,font=font,fill='white')
sheet.save(D/'samples.jpg',quality=94)

