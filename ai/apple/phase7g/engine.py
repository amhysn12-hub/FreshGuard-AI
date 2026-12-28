"""Apple visual review priority. No transmission or food safety inference."""
from collections import Counter
from math import isfinite

LABELS = ('Anthracnose','Black Pox','Healthy','Powdery Mildew')
LEVELS = ('observe','watch','review','priority')
ACTIONS = ('continue_monitoring','inspect_frame','request_inspection','prioritize_inspection')

def assess(samples, seg=.15, confidence=.75, review=.05, priority=.15, persistence=2):
    if not (.15<=seg<=1 and 0<=confidence<=1 and 0<review<priority<=1
            and type(persistence) is int and persistence>=1):
        raise ValueError('invalid policy')
    history, output = [], []
    previous = 'observe'
    for index,(sec,items) in enumerate(samples):
        if sec!=index*5 or sec>120:
            raise ValueError('invalid sample time')
        counts = Counter()
        for label,s,p in items:
            if label not in LABELS or not (0<=s<=1 and 0<=p<=1):
                raise ValueError('invalid detection')
            if s>=seg:
                counts[label if p>=confidence else 'uncertain']+=1
        n = counts.total()
        known = n-counts['uncertain']
        suspected = known-counts['Healthy']
        ratio = suspected/known if known else None
        quality = 'ok' if known>=20 and known>=.8*n else 'insufficient'
        if quality=='ok':
            history.append(ratio)
            history=history[-persistence:]
            floor=min(history) if len(history)==persistence else 0
            level=3 if floor>=priority else 2 if floor>=review else int(ratio>0)
            status,action=LEVELS[level],ACTIONS[level]
        else:
            history.clear()
            status,action='unknown','check_view'
        event=status if status!=previous and status!='observe' else ''
        previous=status
        output.append(dict(seconds=sec,hours=sec*36/60,detected=n,**{k:counts[k] for k in LABELS},
            uncertain=counts['uncertain'],known=known,suspected=suspected,ratio=ratio,
            quality=quality,status=status,event=event,action=action))
    return output

def report(rows):
    if len(rows)!=25 or [r['seconds'] for r in rows]!=list(range(0,121,5)):
        raise ValueError('incomplete journey')
    valid=[r for r in rows if r['quality']=='ok']
    return dict(last=rows[-1],usable_frames=len(valid),
        peak=max((r['ratio'] for r in valid),default=None),
        highest=max((r['status'] for r in valid),key=LEVELS.index,default='unknown'),
        events=[(r['seconds'],r['event']) for r in rows if r['event']])
