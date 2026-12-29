"""Generate five stills only. All visual timing is illustrative, not a biological model."""
from pathlib import Path
import numpy as np, cv2, csv, json, math
from PIL import Image, ImageDraw, ImageFont
ROOT=Path(__file__).resolve().parent
DATA=ROOT.parents[2]/'Resized_224/test'
if not DATA.exists(): DATA=ROOT.parents[5]/'apple/Resized_224/test'
# Share the reviewed 0.15 mask threshold and classifier with the worker.
import sys
sys.path.insert(0, str(ROOT.parents[3]))
from apple.phase7g.inference import masks, classify, labels
base=Image.open(ROOT.parent/'v3/frame_000.png').convert('RGB')
tiles=[(72,0,579,454),(579,0,1088,454),(1088,0,1595,454),(65,454,575,925),(575,454,1097,925),(1097,454,1603,925)]
def detect(im):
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
first=detect(base)
# Fixed art coordinates only. Each inference uses freshly predicted masks.
plan=[
 ('A',255,109,1),('B',796,100,3),('P',921,285,6),
 ('A',1369,108,13),('B',366,543,17),('B',1435,602,20),('P',360,800,23),
 ('A',755,751,28),('A',257,539,32),('B',254,251,35),('P',1354,377,37),
 ('B',1443,200,40),('A',1248,531,44),('P',652,583,47),('B',1222,831,50),('A',1005,87,53)]
names={'A':'Anthracnose','B':'Black Pox','P':'Powdery Mildew'}
files=['Anthracnose/0139_IMG (163)_original.png','Black Pox/0305_IMG (117)_original.png','Powdery Mildew/0456_IMG (18)_original.png']
refs=[np.array(Image.open(DATA/z).convert('RGB'),np.float32) for z in files]
src=np.asarray(base)
def ramp(t):
 t=np.clip(t,0,1)
 return t*t*(3-2*t)
def warp(tex,angle,scale,origin,offset=(0,0)):
 mat=cv2.getRotationMatrix2D(origin,angle,scale)
 mat[:,2]+=np.array([64,64])+offset-np.array(origin)
 return cv2.warpAffine(tex,mat,(128,128),borderMode=cv2.BORDER_REFLECT_101)
def blur(x,r):return cv2.GaussianBlur(x,(0,0),r)
def field(rng,n):return cv2.resize(rng.normal(size=(n,n)).astype('f'),(128,128),interpolation=cv2.INTER_CUBIC)
Y,X=np.mgrid[-64:64,-64:64].astype('f')
def build(i,kind,x,y,start):
 rng=np.random.default_rng(4100+i)
 j,_,a,_,_,_,_=min((r for r in first if r[3]=='ok'),key=lambda r:math.dist(r[5],(x,y)))
 dx,dy=tiles[j][:2]
 m=np.zeros(src.shape[:2],np.uint8)
 m[dy:dy+a.shape[0],dx:dx+a.shape[1]]=a
 loc=np.s_[y-64:y+64,x-64:x+64]
 inside=cv2.distanceTransform(m[loc],cv2.DIST_L2,5)
 assert inside[64,64]>15
 edge=ramp((inside-2)/6)*ramp((57-np.hypot(X,Y))/9)
 original=src[loc].astype('f')
 angle=float(rng.uniform(0,360))
 ox,oy=rng.integers(-12,13,2)
 d=np.hypot(X-ox,Y-oy)
 noise=field(rng,9)
 if kind=='A':
  tex=warp(refs[0],angle,.92,(98,64),(ox,oy))
  radius=rng.uniform(13,17)
  dist=d/radius+.072*noise+.047*field(rng,22)
  birth=np.maximum(dist,0)*.76
  strength=ramp((1.05-dist)/.11)
  color=np.clip(tex,[42,17,20],[114,58,62]).astype('f')
  for n in range(3):
   phi=angle+n*2.01
   sd=np.hypot(X-ox*.4-29*np.cos(phi),Y-oy*.4-29*np.sin(phi))/rng.uniform(2.1,4.6)
   birth=np.minimum(birth,.33+n*.13+sd*.23)
   strength=np.maximum(strength,ramp((1.14-sd)/.44))
  color=np.where((d<radius+1)[:,:,None],color,np.array([87,43,27],dtype='f')+noise[:,:,None]*6)
 elif kind=='B':
  tex=warp(refs[1],angle,.72,(74,102))
  red,green,blue=cv2.split(tex)
  speck=ramp((red-green+10)/46)*ramp((180-green)/85)
  strength=ramp((81-d)/29)*np.clip(speck*1.25+blur(speck,2)*.66,0,1)*ramp((60-d)/20)
  color=tex*.8+np.array([110,66,55],dtype='f')*.2
  birth=np.clip(.25*d/55+.54*ramp(.5+field(rng,32)*.34)+.10*(1-speck),0,.84)
 else:
  # Map real russet networks and the surrounding paler cuticle, preserving local shading.
  examples={2:('0459_IMG (89)_original.png',(89,99)),6:('0473_IMG (108)_original.png',(115,114)),10:('0475_IMG (126)_original.png',(108,115)),13:('0457_IMG (100)_original.png',(112,133))}
  file,origin=examples[i]
  example=np.array(Image.open(DATA/'Powdery Mildew'/file).convert('RGB'),np.float32)
  tex=warp(example,angle,.78,origin)
  red,green,blue=cv2.split(tex)
  network=ramp((red-green+6)/32)
  strength=(.78+.21*network)*ramp((64-np.hypot(X,Y))/12)
  color=tex*np.clip((original[:,:,1:2]+12)/232,.58,1.0)*(1-.13*network[:,:,None])
  birth=np.clip(.63*d/55+.03*noise,0,.71)
 strength*=edge
 # Independent, unchanging target pigment. Smooth monotone opacity at every pixel.
 delta=(np.clip(color,0,255)-original)*strength[:,:,None]
 duration=min(36.+i*.65,(72-start)*1.04)
 return loc,delta,birth,duration
layers=[build(i,*p) for i,p in enumerate(plan)]
def patch(i,h):
 loc,delta,birth,duration=layers[i]
 p=(h-plan[i][3])/duration
 alpha=ramp((p-birth)/(.23 if plan[i][0]=='A' else .34))
 return np.rint(delta*alpha[:,:,None]).astype(np.int16)
def render(h):
 frame=src.astype(np.int16)
 for i,(loc,*_) in enumerate(layers):frame[loc]+=patch(i,h)
 return Image.fromarray(np.clip(frame,0,255).astype('uint8'))
def strip(indices):
 sheet=Image.new('RGB',(5*132+55,len(indices)*135+30),'#112638')
 draw=ImageDraw.Draw(sheet)
 font=ImageFont.truetype('arial.ttf',17)
 for n,h in enumerate([0,18,36,54,72]):
  im=render(h)
  draw.text((94+132*n,5),str(h)+' h',font=font,fill='#87f3c8')
  for row,i in enumerate(indices):
   k,x,y,start=plan[i]
   draw.text((6,84+row*135),f'{k}{i+1:02}',font=font,fill='white')
   sheet.paste(im.crop((x-64,y-64,x+64,y+64)),(54+n*132,30+row*135))
 return sheet
def savecsv(filename,rows):
 with (ROOT/filename).open('w',newline='') as f:
  w=csv.DictWriter(f,fieldnames=list(rows[0]))
  w.writeheader()
  w.writerows(rows)
def verify():
 occupied=np.zeros(src.shape[:2],np.uint8)
 for loc,delta,_,_ in layers:occupied[loc]+=np.any(delta!=0,axis=2)
 assert occupied.max()==1
 checks=[]
 for i,(k,x,y,start) in enumerate(plan):
  prev=patch(i,0)
  assert not prev.any()
  for h in np.arange(.25,72.01,.25):
   change=patch(i,h)
   assert np.all(np.abs(change)>=np.abs(prev))
   prev=change
   if h%3==0:
    checks.append(dict(id=f'{k}{i+1:02}',hours=h,pixels=int(np.any(change!=0,axis=2).sum())))
  assert prev.any()
 savecsv('progress.csv',checks)
 print('OK: 16 independent masks, 288 increments per fruit, no reversals')
def run():
 verify()
 summary=[];details=[];tracking=[]
 for hour in (0,18,36,54,72):
  im=render(hour)
  if not hour:assert np.array_equal(np.asarray(im),src)
  sec=hour*5//3
  im.save(ROOT/f'frame_{sec:03}.png')
  rs=detect(im)
  pred=[]
  for j in range(0,len(rs),16):
   pred.extend(classify([r[1] for r in rs[j:j+16]]))
  ids=[i for i,r in enumerate(rs) if r[3]=='ok']
  row=dict(hours=hour,seconds=sec,raw=len(rs),filtered=len(ids))
  for l in labels:
   row['raw_'+l]=sum(pred[i][0]==l for i in ids)
   row[l]=sum(pred[i][0]==l and pred[i][1]>=.70 for i in ids)
  row['uncertain']=sum(pred[i][1]<.7 for i in ids)
  assert row['filtered']==sum(row[l] for l in labels)+row['uncertain']
  print(row,flush=True)
  summary.append(row)
  for (j,w,a,why,pts,center,s),(k,v) in zip(rs,pred):
   details.append(dict(hours=hour,crate=j+1,x=center[0],y=center[1],segmentation=s,filter_result=why,classification=k,probability=v,result='excluded' if why!='ok' else k if v>=.70 else 'uncertain'))
  for i,(k,x,y,start) in enumerate(plan):
   pairs=[]
   for idx in ids:
    j,_,mask,*_=rs[idx]
    left,top,right,bottom=tiles[j]
    if left<=x<right and top<=y<bottom and mask[y-top,x-left]:pairs.append(idx)
   name,score=pred[pairs[0]] if len(pairs)==1 else ('unmatched',0)
   tracking.append(dict(id=f'{k}{i+1:02}',x=x,y=y,start_hour=start,simulated_pattern=names[k],hour=hour,changed_pixels=int(np.any(patch(i,hour)!=0,axis=2).sum()),prediction=name,confidence=score,accepted=name if score>=.70 or not score else 'uncertain'))
 savecsv('summary.csv',summary)
 savecsv('detections.csv',details)
 savecsv('tracking.csv',tracking)
 strip(range(16)).save(ROOT/'all_apples.png')
 strip([0,1,2,5,7,15]).save(ROOT/'comparison.png')
 film=Image.new('RGB',(7*132,164),'#112638')
 draw=ImageDraw.Draw(film)
 for col,h in enumerate(range(54,73,3)):
  x,y=plan[-1][1:3]
  film.paste(render(h).crop((x-64,y-64,x+64,y+64)),(col*132+2,32))
  draw.text((col*132+43,6),str(h)+' h',fill='white',font=ImageFont.truetype('arial.ttf',18))
 film.save(ROOT/'late_detail.png')
if __name__=='__main__':run()
