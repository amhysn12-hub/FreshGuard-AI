"""Run from ai with python -B -m worker.tests.integration_7h."""
import os
import base64
import csv
import json
import subprocess
import sys
import time
from pathlib import Path
import cv2
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
PHASE = ROOT / "apple/phase7g"


def check():
    summaries = []
    with subprocess.Popen([sys.executable,"-B","-m","worker.bridge"],cwd=ROOT,
                          stdin=subprocess.PIPE,stdout=subprocess.PIPE,text=True) as proc:
        def send(s):
            proc.stdin.write(s+"\n")
            proc.stdin.flush()
        try:
            for bad in ["0",'{"product":"apple","shipment_number":true}',
                        '{"product":"pear","shipment_number":1}','{"shipment_number":1}']:
                send(bad)
                assert proc.stdout.readline().strip()=="null"
            for number,product,scene in [(101,"apple","mixed"),(99,"banana","preventive"),
                                         (100,"apple","healthy"),(100,"banana","adaptive"),
                                         (103,"apple","mixed"),(101,"banana","emergency")]:
                apple = product=="apple"
                print("start",scene,flush=True)
                if apple:
                    with open(PHASE/(scene+"_readings.csv")) as f:
                        expected=list(csv.DictReader(f))
                started=time.perf_counter()
                send(str(number) if number==99 else json.dumps(dict(product=product,shipment_number=number)))
                rows=[]
                for i in range(25):
                    data=json.loads(proc.stdout.readline())
                    assert data is not None,(scene,i)
                    r,encoded=data
                    if i==0:print(list(r),flush=True)
                    image=cv2.imdecode(np.frombuffer(base64.b64decode(encoded,validate=True),np.uint8),1)
                    assert image is not None and image.size
                    assert r["scenario"]==scene and r["elapsed_seconds"]==5*i and not r["fixed_masks"]
                    assert sum(r["counts"].values())==r["regions"]
                    if apple:
                        assert r["product"]==product and r["shipment_number"]==number
                        assert r["frame_index"]==min(i*150,3599) and r["simulated_hours"]==3*i
                        assert image.shape[:2]==(940,1672)
                        assert not {"science","decision","air_temperature","ripeness_ratio"} & r.keys()
                        assert r["regions"]+r["duplicates"]+r["quality_rejected"]==r["detected"]
                        e=expected[i]
                        assert all(int(e[k])==v for k,v in r["counts"].items()),(i,r["counts"],e)
                        a=r["apple_assessment"]
                        assert all(str(a[k])==e[k] for k in ("quality","event","action","status","known","suspected","ratio"))
                        assert ("apple_report" in r)==(i==24)
                    else:
                        assert "apple_assessment" not in r and "apple_report" not in r
                        assert set(r["counts"])=={"unripe","ripe","overripe","rotten","uncertain"}
                    rows.append(r)
                    send("next")
                if apple:
                    assert rows[-1]["apple_report"]==json.loads((PHASE/"report.json").read_text())[scene]
                summary=dict(scene=scene,number=number,mode=r["mode"],seconds=round(time.perf_counter()-started,2),
                             readings=len(rows),last=r["counts"],regions=r["regions"])
                print(summary,flush=True)
                summaries.append(summary)
                if os.getenv("FG_WRITE_TEST_REPORTS") == "1":
                    (PHASE/f"worker_{scene}_{number}.json").write_text(json.dumps(rows,indent=2,allow_nan=False))
            proc.stdin.close()
            assert proc.wait(timeout=60)==0
        finally:
            if proc.poll() is None:proc.kill()
    print("PASS",len(summaries),flush=True)
if __name__=="__main__":check()
