"""Aggregate only. Compare MobileNet V3 input fusion to simulated stage assignments.
Run with python -B. No weight updates. Scene-held-out weights use the other two
scenes' inverse class-balanced multiclass Brier loss. The full scene is held out
including every timepoint and repeated view of each fruit.
"""
from pathlib import Path
import csv,sys,time
import numpy as np,cv2
out=Path(__file__).resolve().parent
root=out.parent
sys.path.insert(0,str(root/'evaluation'))
import compare as q
base=root/'realism_v2'
names=['unripe','ripe','overripe','rotten']
scenes=['preventive','adaptive','emergency']
# Same cumulative stage thresholds as the approved realism_v2 reference set.
levels=[[[0,2,5,8,10],[0]*5,[0]*5],[[25,35,45,50,53],[0,2,5,7,9],[0,0,1,1,2]],[[30,38,57,64,67],[0,2,9,13,15],[0,0,1,2,3]]]
def save(name,rows):
    with open(out/(name+'.csv'),'w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
def ranks(i,lab,img):
    # Reconstruct fixed simulation ranks independently of model predictions.
    pos=lab>0
    idx=lab[pos]
    hue=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)[pos][:,0]
    area=np.bincount(idx)
    ids=np.where(area>0)[0]
    score=np.bincount(idx,weights=hue)/np.maximum(1,area)+np.random.default_rng(653+i).normal(0,1.35,len(area))
    order=ids[np.argsort(score[ids])]
    early=order[:int(.30*len(ids))]
    chosen=early[area[early]>4000][:4]
    order=np.r_[chosen,order[~np.isin(order,chosen)]]
    rank=np.zeros(len(area),'f')
    rank[order]=(np.arange(len(ids))+.5)/len(ids)
    return rank
def assign(p,t):
    return np.where(p.max(1)>=t,p.argmax(1),4)
def fuse(a,b,w,t):
    x,y=assign(a,t),assign(b,t)
    return dict(baseline=x,white112=y,agreement=np.where(x==y,x,4),
        mean=assign((a+b)*.5,t),weighted=assign(a*w+b*(1-w),t))
def calibrate(data,held):
    other=[row for row in data if row[0]!=held]
    y=np.concatenate([row[3] for row in other])
    losses=[]
    for branch in [4,5]:
        p=np.vstack([row[branch][row[2]] for row in other])
        loss=((p-np.eye(4)[y])**2).sum(1)
        losses.append(np.mean([loss[y==k].mean() for k in range(4)]))
    return losses[1]/sum(losses)
@q.torch.inference_mode()
def collect():
    data=[];timing=[]
    for size in [128,112]:
        q.infer(np.zeros((16,size,size,3),np.uint8))
    for i,scene in enumerate(scenes):
        folder=root/['masks','uneven','emergency/v3'][i]
        path=base/'previews'/scene
        img=cv2.imread(str(path/'frame_000.png'))
        lab=cv2.imread(str([folder/'peel_labels.png',folder/'labels.png',root/'videos/protected/03_emergency/render_only.png'][i]),-1)
        if i==0:
            lab[lab==75]=66;lab[lab==78]=72
        rank=ranks(i,lab,img)
        with np.load(folder/'instances.npz') as z:m,c=z['masks'],z['confidence']
        boxes,dup,weak=q.profile(m,c,img)
        links={}
        for j in np.argsort(-c):
            if weak[j] or dup[j]:continue
            b=boxes[j];vals=lab[b][m[j][b]]
            k=np.bincount(vals).argmax()
            if k and (vals==k).mean()>=.70:links.setdefault(k,j)
        inds=np.array(list(links.values()))
        rr=rank[list(links.keys())]
        print(scene,len(c),len(inds),flush=True)
        for z,sec in enumerate(range(0,121,30)):
            im=cv2.imread(str(path/f'frame_{sec:03}.png'))
            r,o,d=(np.array(levels[i])[:,z]/100)
            y=np.select([rr<d,rr<o,rr<r],[3,2,1],default=0)
            branches=[];ms=[]
            for size,bg in [(128,180),(112,245)]:
                start=time.perf_counter()
                batch=np.stack([q.prepare(im,b,mask,size,bg) for b,mask in zip(boxes,m)])
                p=np.vstack([q.infer(batch[j:j+16]) for j in range(0,len(m),16)])[:,q.order]
                ms.append(1000*(time.perf_counter()-start))
                assert np.isfinite(p).all() and np.allclose(p.sum(1),1)
                branches.append(p)
            timing.append(dict(scene=scene,second=sec,regions=len(c),baseline_ms=round(ms[0],2),white112_ms=round(ms[1],2),dual_ms=round(sum(ms),2)))
            data.append((i,sec,inds,y,*branches,dup,weak))
        del m
    return data,timing
def main():
    data,timing=collect()
    weights=[calibrate(data,i) for i in range(3)]
    prior={(r['scene'],int(r['second']),r['method'],float(r['threshold']),r['simulated']):r for r in csv.DictReader(open(base/'reports/by_target.csv')) if r['version']=='new'}
    frames=[];tables={};errors=0;checked=0
    for i,sec,inds,y,a,b,dup,weak in data:
        for t in [0,.6,.7,.8]:
            start=time.perf_counter()
            preds=fuse(a,b,weights[i],t)
            if t==.7:timing[5*i+sec//30]['all_rules_ms']=round((time.perf_counter()-start)*1000,3)
            for method,pred in preds.items():
                matrix=np.bincount(y*5+pred[inds],minlength=20).reshape(4,5)
                if method in ('baseline','white112') and t in (0,.7):
                    for k,n in enumerate(names):
                        priorrow=prior[(scenes[i],sec,method,t,n)]
                        assert list(matrix[k])==[int(priorrow[u]) for u in names+['uncertain']],(i,sec,t,method,k)
                        checked+=1
                for group in ['all',scenes[i]]+(['end'] if sec==120 else []):
                    key=(t,method,group)
                    tables[key]=tables.get(key,0)+matrix
                final=np.where(weak,4,pred)[~dup]
                counts=np.bincount(final,minlength=5)
                assert counts.sum()+dup.sum()==len(a)
                frames.append(dict(scene=scenes[i],second=sec,method=method,threshold=t,raw=len(a),duplicates=dup.sum(),**dict(zip(names+['uncertain'],counts))))
    summaries=[];conf=[]
    for (t,method,group),m in tables.items():
        n=m.sum();unknown=m[:,4].sum();right=m.trace()
        fields=dict(group=group,method=method,threshold=t)
        row=dict(**fields,n=n,correct=right,unknown=unknown,wrong=n-unknown-right,coverage_pct=round(100*(n-unknown)/n,2),matched_of_decided_pct=round(100*right/max(1,n-unknown),2),rot_hit=m[3,3],rot_false_alert=m[:3,3].sum(),rot_missed_decided=m[3,:3].sum(),rot_uncertain=m[3,4],over_hit=m[2,2],over_as_rot=m[2,3])
        summaries.append(row)
        for k in range(4):conf.append(dict(**fields,simulated=names[k],**dict(zip(names+['uncertain'],m[k]))))
        if t==.7 and group in ['all','end']:print(group,method,*list(row.values())[3:])
    print('prior aggregate rows verified',checked)
    print('baseline weights',weights)
    for i in range(3):
        sub=timing[i*5:i*5+5]
        print(scenes[i],np.median([r['dual_ms'] for r in sub]),max(r['dual_ms'] for r in sub))
    save('timing',timing);save('summary',summaries);save('confusion',conf);save('counts',frames)
    save('weights',[dict(held_out=scenes[i],baseline=w,white112=1-w) for i,w in enumerate(weights)])
if __name__=='__main__':main()
