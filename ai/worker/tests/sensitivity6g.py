"""Fixed observation replay for controller sensitivity. No counterfactual efficacy claim."""
import json
from itertools import product
from worker.config import HERE, SCENARIOS
from worker.thermal.simulator import Simulation
from worker.thermal.config import WEIGHTS

def replay(scene,weights,buffer,reference):
    sim=Simulation(scene,weights=weights,buffer=buffer,reference=reference)
    data=json.loads((HERE/"tests"/(scene+"_fresh.json")).read_text())
    rows=[sim.step(r["counts"]) for r in data]
    assert len(rows)==25
    return rows

def main():
    results=[]
    for scene in SCENARIOS:
        baseline=replay(scene,WEIGHTS,48,.02)
        for w,b,v in product([WEIGHTS,(.55,.15,.15,.15),(.25,.40,.20,.15),
                                  (.25,.20,.40,.15),(.30,.20,.15,.35),(.25,)*4],
                                  [24,48,72],[.01,.02,.03]):
            rows=replay(scene,w,b,v)
            temps=[r['target_c'] for r in rows]
            assert min(temps)>=13.5 and max(temps)<=14
            if scene=="emergency":
                assert rows[6]["decision"]=="heat_emergency"
            assert all(not r["changed"] or r["decision"] in ("cold_guard","heat_emergency","ripeness") for r in rows)
            results.append(dict(scene=scene,weights=w,buffer_hours=b,reference=v,
                transitions=sum(r["changed"] for r in rows),
                total_variation=round(sum(abs(x-y) for x,y in zip(temps,temps[1:])),5),
                max_delta_vs_default=round(max(abs(r["target_c"]-a["target_c"]) for r,a in zip(rows,baseline)),5),
                final=round(temps[-1],5),exposure=round(rows[-1]["thermal_age_hours"],3)))
    (HERE.parents[1]/"docs/sensitivity6g.json").write_text(json.dumps(results,indent=2))
    for scene in SCENARIOS:
        subset=[r for r in results if r["scene"]==scene]
        print(scene,len(subset),[(k,min(r[k] for r in subset),max(r[k] for r in subset))
          for k in ("transitions","max_delta_vs_default","final","exposure")])
        print(next(r for r in subset if r['weights']==WEIGHTS and r['buffer_hours']==48 and r['reference']==.02))

if __name__=="__main__":
    main()

