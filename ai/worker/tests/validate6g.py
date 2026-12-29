"""Aggregate calibration on the classification validation split only."""
import json
from pathlib import Path
import cv2
import numpy as np
from worker.config import HERE, CLASSES
from worker.video_processor import Worker
from worker.preprocessing import Region,filter_masks

def metrics(pairs):
    truth=np.array([t for t,p in pairs])
    probs=np.stack([p for t,p in pairs])
    correct=truth==probs.argmax(1)
    conf=probs.max(1)
    def stats(th):
        mask=conf>=th
        accepted=int(mask.sum())
        return dict(threshold=th,retained=accepted,coverage=round(accepted/len(truth),4),
                    accuracy=round(float(correct[mask].mean()),4) if accepted else None,
                    error_count=int((~correct&mask).sum()),
                    correct_by_class={k:int((mask&correct&(truth==i)).sum()) for i,k in enumerate(CLASSES)})
    return [stats(x) for x in [0,.5,.55,.6,.65,.7,.75,.8,.85,.9,.95]]

def main():
    from worker.config import banana_asset
    base=banana_asset("FreshGuard_Split/valid")
    worker=Worker()
    images=[]
    counts={}
    for i,c in enumerate(CLASSES):
        paths=sorted(p for p in (base/c).iterdir() if p.suffix.lower() in ('.jpg','.jpeg','.png','.webp'))
        counts[c]=len(paths)
        for p in paths:
            im=cv2.imread(str(p))
            if im is None: raise ValueError(p.name)
            h,w=im.shape[:2]
            r=Region(0,0,np.ones((h,w),bool),w*h)
            images.append((i,worker.classifier.predict(im,[r])[0]))
        print(c,len(images),flush=True)
    results=dict(classes=counts,whole_image=metrics(images),segmentation_proxy=[])
    # Render labels are a proxy only. They are not independent annotations.
    from worker.dynamic_scene import load
    for i in range(3):
        im,lab,*_=load(i)
        result=worker.segmenter.model.predict(im,imgsz=1024,conf=.12,retina_masks=True,
            device=worker.device,save=False,verbose=False)[0]
        masks=result.masks.data.bool().cpu().numpy()
        conf=result.boxes.conf.cpu().numpy()
        for cut in [.12,.18,.22,.28,.35,.45]:
            regions=filter_masks(im,masks[conf>=cut],conf[conf>=cut])
            results['segmentation_proxy'].append(dict(scene=i,cut=cut,
                render_labels=int(len(np.unique(lab))-1),regions=regions.raw-regions.duplicates,
                usable=len(regions.usable)))
    path=HERE.parents[1]/'docs/validation6g.json'
    path.write_text(json.dumps(results,indent=2))
    print([(s['threshold'],s['coverage'],s['accuracy']) for s in results['whole_image']])

if __name__=='__main__':
    main()

