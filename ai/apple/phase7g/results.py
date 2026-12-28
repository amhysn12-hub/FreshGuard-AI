from engine import assess,report,LABELS
import csv,json,itertools
from pathlib import Path

def read(path):
    with open(path,encoding='utf-8-sig') as f:return list(csv.DictReader(f))
def save(path,rows):
    with open(path,'w',newline='',encoding='utf-8') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)
def samples(name):
    groups={}
    for r in read(name+'.csv'):
        t=int(r['seconds'])
        assert int(r['frame'])==min(3599,t*30)
        group=groups.setdefault(t,[])
        if r['filter']=='ok':group.append((r['label'],float(r['seg']),float(r['score'])))
    assert len(groups)==25
    return list(groups.items())

if __name__=='__main__':
    v=read('validation.csv')
    grid=[]
    for s,c in itertools.product([.15,.20,.25,.35],[.60,.70,.75,.80,.85,.90]):
        keep=[r for r in v if float(r['seg'])>=s and float(r['score'])>=c]
        grid.append(dict(seg=s,confidence=c,total=len(v),accepted=len(keep),
            correct=sum(r['label']==r['truth'] for r in keep),unknown=len(v)-len(keep)))
    save('validation_grid.csv',grid)
    sensitivity=[]
    policies=[]
    results={}
    for name,folder in [('healthy','healthy'),('mixed','mixed/v4')]:
        data=samples(name)
        baseline=assess(data,confidence=.70)
        old=read(Path('../simulation')/folder/'video_summary.csv')
        delta=[r['seconds'] for r,o in zip(baseline,old,strict=True)
               if any(r[k]!=int(o[k]) for k in ('seconds',*LABELS,'uncertain')) or r['detected']!=int(o['filtered'])]
        print('baseline differences',name,delta)
        save(name+'_070.csv',baseline)
        rows=assess(data)
        save(name+'_readings.csv',rows)
        results[name]=report(rows)
        print(name,results[name])
        for g in grid:
            a=assess(data,g['seg'],g['confidence'])
            sensitivity.append(dict(clip=name,seg=g['seg'],confidence=g['confidence'],
                **{k:sum(r[k] for r in a) for k in ('detected',*LABELS,'uncertain','suspected')},
                last_ratio=a[-1]['ratio'],first_signal=next((r['seconds'] for r in a if r['suspected']),None)))
        for lo,hi,num in itertools.product([.03,.05,.07],[.10,.15,.18],[1,2,3]):
            a=assess(data,review=lo,priority=hi,persistence=num)
            policies.append(dict(clip=name,review=lo,priority=hi,persistence=num,
                **{'first_'+k:next((r['seconds'] for r in a if r['status']==k),None) for k in ('watch','review','priority')}))
    save('thresholds.csv',sensitivity)
    save('policies.csv',policies)
    Path('report.json').write_text(json.dumps(results,indent=2,allow_nan=False))
