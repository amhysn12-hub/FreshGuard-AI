"""Run the three real models/scene loops and record aggregate diagnostics."""
import json
from pathlib import Path
import cv2
import numpy as np
from worker.video_processor import Worker
from worker.dynamic import run
from worker.config import HERE

def main():
    dest=HERE.parents[1]/'docs/6G'
    dest.mkdir(exist_ok=True)
    worker=Worker()
    predict=worker.classifier.predict
    thresholds={}
    def record(*args):
        scores=predict(*args)
        thresholds.update({str(t):int((scores.max(1)>=t).sum()) for t in [.6,.65,.70,.75,.8]})
        return scores
    worker.classifier.predict=record
    grid=[]
    for number in (100002,100003,100004):
        rows=[]
        frames=[]
        for r,image in run(worker,number):
            name=r['scenario']
            t=r['elapsed_seconds']
            r["accepted_by_threshold"]=thresholds.copy()
            rows.append(r)
            if t in (0,60,120):
                tile=cv2.resize(image,(480,270),interpolation=cv2.INTER_AREA)
                tile=cv2.copyMakeBorder(tile,34,0,0,0,cv2.BORDER_CONSTANT,value=(63,46,8))
                cv2.putText(tile,f"{name.title()}   {t*3//5}h    Air {r['air_c']:.2f} C   Set {r['target_c']:.2f} C",
                    (10,23),cv2.FONT_HERSHEY_SIMPLEX,.53,(255,255,255),1,cv2.LINE_AA)
                frames.append(tile)
                print(name,t,r["counts"],r["target_c"],flush=True)
        grid.append(np.hstack(frames))
        (dest/(name+'.json')).write_text(json.dumps(rows,allow_nan=False,indent=2))
    assert cv2.imwrite(str(dest/'scenes.jpg'),np.vstack(grid))

if __name__=="__main__":
    main()

