from inference import D,A,labels,masks,classify,detect,Image,cv2
import inference as model
import csv
assert list(labels)==['Anthracnose','Black Pox','Healthy','Powdery Mildew']
clips={
'healthy':('healthy/apple_01_healthy.mp4',[(23,20,562,445),(562,20,1098,445),(1098,20,1651,445),(6,445,555,917),(555,445,1103,917),(1103,445,1664,917)]),
'mixed':('mixed/v4/apple_02_mixed.mp4',[(72,0,579,454),(579,0,1088,454),(1088,0,1595,454),(65,454,575,925),(575,454,1097,925),(1097,454,1603,925)])}
def run():
 with open('validation.csv','w',newline='') as f:
  out=csv.writer(f)
  out.writerow(['file','truth','seg','label','score','direct','confidence'])
  for label in labels:
   for path in sorted((A/'Resized_224/valid'/label).glob('*')):
    im=Image.open(path).convert('RGB')
    candidates=masks(im)
    direct=classify([im])[0]
    result=[candidates[0][1],*classify([candidates[0][2]])[0]] if candidates else [0,'',0]
    out.writerow([path.name,label,*result,*direct])
 print('validation complete',flush=True)
 for name,(rel,tiles) in clips.items():
  cap=cv2.VideoCapture(str(D.parent/'simulation'/rel))
  assert cap.isOpened() and cap.get(5)==30 and cap.get(7)==3600
  pos=-1
  with open(name+'.csv','w',newline='') as f:
   out=csv.writer(f)
   out.writerow(['seconds','frame','tile','x','y','filter','seg','label','score'])
   for sec in range(0,121,5):
    target=min(sec*30,3599)
    while pos<target:
     if not cap.grab(): raise IOError(pos)
     pos+=1
    ok,frame=cap.retrieve()
    assert ok and frame.shape==(940,1672,3)
    rows=detect(Image.fromarray(cv2.cvtColor(frame,cv2.COLOR_BGR2RGB)),tiles)
    pred=[]
    for i in range(0,len(rows),16):pred+=classify([r[1] for r in rows[i:i+16]])
    for (tile,_,_,why,_,xy,seg),p in zip(rows,pred,strict=True):
     out.writerow([sec,pos,tile,*xy,why,seg,*p])
    if not rows:out.writerow([sec,pos,-1,0,0,'empty',0,'',0])
    f.flush()
    if sec%30==0:print(name,sec,len(rows),flush=True)
  cap.release()
if __name__=='__main__':run()
