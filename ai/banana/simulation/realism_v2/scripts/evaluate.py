from simulate_ripening import *
import sys
sys.path.insert(0,str(root/'evaluation'))
import compare as q
from collections import Counter
classes=['unripe','ripe','overripe','rotten']
results=[];detail=[]
def write(name,rows):
    with open(base/'reports'/name,'w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys())
        w.writeheader();w.writerows(rows)
@q.torch.inference_mode()
def run():
    panels=[]
    for i,scene in enumerate(scenes):
        img,lab,ranks,times=load(i)
        data=np.load(root/folders[i]/'instances.npz')
        m,c=data['masks'],data['confidence']
        boxes,duplicate,weak=q.profile(m,c,img)
        # Associate each detection to a single dominant rendered region.
        links={}
        for j in np.argsort(-c):
            if weak[j] or duplicate[j]:continue
            b=boxes[j]
            vals=lab[b][m[j][b]]
            k=np.bincount(vals).argmax()
            if k and (vals==k).mean()>=.70:links.setdefault(k,j)
        inds=np.array(list(links.values()))
        levels=ranks[list(links.keys())]
        print(scene,len(m),len(links),flush=True)
        panel=[]
        for sec in range(0,121,30):
            orig=cv2.imread(str(old(i)/f'frame_{sec:03}.png'))
            new=cv2.imread(str(base/'previews'/scene/f'frame_{sec:03}.png'))
            if sec==0:assert np.array_equal(orig,new)
            assert np.array_equal(orig[lab==0],new[lab==0])
            panel.append(cv2.resize(new,(600,338),interpolation=cv2.INTER_AREA))
            r,o,d=limits(times[sec])
            target=np.select([levels<d,levels<o,levels<r],[3,2,1],default=0)
            for method,size,bg in [('baseline',128,180),('white112',112,245)]:
                for ver,im in [('old',orig),('new',new)]:
                    batch=np.stack([q.prepare(im,b,mask,size,bg) for b,mask in zip(boxes,m)])
                    p=np.vstack([q.infer(batch[j:j+16]) for j in range(0,len(m),16)])[:,q.order]
                    assert np.isfinite(p).all() and np.allclose(p.sum(1),1)
                    for threshold in [0,.7]:
                        ok=(~(duplicate|weak)&(p.max(1)>=threshold)) if threshold else np.ones(len(m),bool)
                        pred=np.where(ok,p.argmax(1),4)
                        row=dict(scene=scene,second=sec,method=method,version=ver,threshold=threshold)
                        def counts(arr):
                            return dict(zip(classes+['uncertain'],np.bincount(arr,minlength=5)))
                        results.append(dict(**row,duplicates=int(duplicate.sum()) if threshold else 0,**counts(pred[~duplicate] if threshold else pred)))
                        for a,k in enumerate(classes):
                            group=pred[inds][target==a]
                            detail.append(dict(**row,simulated=k,sample=len(group),**counts(group)))
        panels.append(np.vstack(panel))
        del m
    write('comparison.csv',results)
    write('by_target.csv',detail)
    merged=[]
    for method in ['baseline','white112']:
        for version in ['old','new']:
            for threshold in [0,.7]:
                for group in ['all','end']:
                    for k in classes:
                        sel=[a for a in detail if a['method']==method and a['version']==version and a['threshold']==threshold and a['simulated']==k and (group=='all' or a['second']==120)]
                        merged.append(dict(method=method,version=version,threshold=threshold,frames=group,simulated=k,**{b:sum(a[b] for a in sel) for b in ['sample']+classes+['uncertain']}))
    write('summary.csv',merged)
    assert cv2.imwrite(str(base/'previews/stages.jpg'),np.hstack(panels),[1,95])
    assert cv2.imwrite(str(base/'previews/before_after.jpg'),np.vstack([np.hstack([cv2.resize(cv2.imread(str(p/'frame_120.png')),(800,450),interpolation=cv2.INTER_AREA) for p in [old(i),base/'previews'/scenes[i]]]) for i in range(3)]),[1,95])
if __name__=='__main__':run()
