from pathlib import Path
import numpy as np,cv2,random,csv,hashlib
base=Path(__file__).resolve().parents[1]
root=base.parent
split=(root.parent/'FreshGuard_Split' if (root.parent/'FreshGuard_Split').exists() else root.parents[3]/'banana/FreshGuard_Split')
names=['unripe','ripe','overripe','rotten']
def samples(part,k):
    files=sorted(p for p in (split/part/k).iterdir() if p.suffix.lower() in ('.jpg','.jpeg','.png','.webp','.bmp'))
    return random.Random(6262+names.index(k)).sample(files,50 if part=='train' else 20)
def feature(im):
    im=cv2.resize(im,(256,round(im.shape[0]*256/im.shape[1])),interpolation=cv2.INTER_AREA)
    im=cv2.medianBlur(im,5)
    h,s,v=cv2.split(cv2.cvtColor(im,cv2.COLOR_BGR2HSV))
    lab=cv2.cvtColor(im,cv2.COLOR_BGR2LAB)
    # coarse colour selection, largest closed component, then erode the rim
    raw=((h>=4)&(h<58)&(s>53)&(v>24)).astype('uint8')
    n,l,a,_=cv2.connectedComponentsWithStats(cv2.morphologyEx(raw,cv2.MORPH_CLOSE,np.ones((11,11),'uint8')))
    if n<2:return None
    mask=cv2.erode((l==1+a[1:,4].argmax()).astype('uint8'),np.ones((5,5),'uint8'))>0
    if mask.sum()<500:return None
    ref=np.percentile(v[mask],85)
    dark=mask&(v<.62*ref)
    area=cv2.connectedComponentsWithStats(dark.astype('uint8'))[2][1:,4]
    grad=cv2.magnitude(cv2.Sobel(v,5,1,0),cv2.Sobel(v,5,0,1))/8
    y,x=np.where(mask)
    p=np.stack([x,y],1).astype('f')
    center,axes=cv2.PCACompute(p,mean=None)
    z=(p-center)@axes[0]
    edge=(z<np.percentile(z,20))|(z>np.percentile(z,80))
    detail=cv2.absdiff(v,cv2.GaussianBlur(v,(9,9),2))
    selected=mask&(s>53)&(v>=.62*ref)
    if not selected.any():return None
    return [np.median(h[selected])*2,np.median(s[selected])/255,np.median(v[mask])/255,*np.median(lab[mask],0),dark.sum()/len(x),area.max(initial=0)/len(x),np.sum(area>8),dark[mask][edge].mean(),dark[mask][~edge].mean(),detail[mask].mean(),np.percentile(grad[mask],90)]
if __name__=='__main__':
    fields='hue_deg saturation brightness L8 a8 b8 dark_fraction largest_dark spots end_dark center_dark detail gradient90'.split()
    digests=set()
    with open(base/'reference_stats/stats.csv','w',newline='') as f:
        w=csv.writer(f);w.writerow(['split','class','sampled','usable',*fields])
        for part in ['train','test']:
            for k in names:
                vals=[]
                files=samples(part,k)
                for path in files:
                    digest=hashlib.sha256(path.read_bytes()).digest()
                    if part=='test':assert digest not in digests
                    else:digests.add(digest)
                    row=feature(cv2.imread(str(path)))
                    if row:vals.append(row)
                r=[part,k,len(files),len(vals),*np.median(vals,0).round(4)]
                w.writerow(r); print(*r)
