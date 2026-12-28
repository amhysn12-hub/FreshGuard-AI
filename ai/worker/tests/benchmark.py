"""Compare modes on all three local clips. Store only aggregate readings."""
from pathlib import Path
import json,time,statistics
from worker.video_processor import Worker
from worker.config import select

def main():
    start=time.perf_counter()
    w=Worker()
    print('loaded',w.device,round(time.perf_counter()-start,2),flush=True)
    for fixed in [False,True]:
        for number in (100002,100003,100001):
            name,_=select(number)
            rows=[]
            for r in w.run(number,fixed=fixed):
                assert sum(r['counts'].values())==r['regions']==r['detected']-r['duplicates']
                assert r['scenario']==name and r['elapsed_seconds']==len(rows)*5
                rows.append(r)
                if len(rows) in [1,13,25]:
                    print(name,fixed,len(rows),r['regions'],r['timings_ms']['total'],flush=True)
            assert len(rows)==25 and rows[-1]['frame_index']==3599
            label='fixed' if fixed else 'fresh'
            (Path(__file__).parent/f'{name}_{label}.json').write_text(json.dumps(rows,allow_nan=False,indent=2))
            print(name,label,'done',flush=True)

if __name__=='__main__':main()

