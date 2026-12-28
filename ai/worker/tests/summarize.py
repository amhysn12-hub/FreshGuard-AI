import csv,json,statistics
from pathlib import Path
folder=Path(__file__).parent
rows=[]
for label in ['fresh','fixed']:
    for scene in ['preventive','adaptive','emergency']:
        data=json.loads((folder/f'{scene}_{label}.json').read_text())
        assert [r['elapsed_seconds'] for r in data]==list(range(0,121,5))
        assert all(r['simulated_hours']==j*3 and r['regions']==sum(r['counts'].values()) and r['detected']==r['duplicates']+r['regions'] for j,r in enumerate(data))
        regions=[r['regions'] for r in data]
        if label=='fixed':
            assert len(set(regions))==1
        times=[r['timings_ms']['total'] for r in data]
        row=dict(mode=label,scenario=scene,readings=len(data),min_regions=min(regions),max_regions=max(regions),median_ms=statistics.median(times),max_ms=max(times),median_seg_ms=statistics.median(r['timings_ms']['segmentation_filter'] for r in data),median_class_ms=statistics.median(r['timings_ms']['classification'] for r in data),**{'end_'+k:v for k,v in data[-1]['counts'].items()})
        rows.append(row)
with open(folder/'summary.csv','w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=rows[0].keys())
    w.writeheader()
    w.writerows(rows)

