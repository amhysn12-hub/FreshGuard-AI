"""Audit only the saved bridge results from integration_7h."""
import json
import math
from pathlib import Path

root = Path(__file__).resolve().parents[2] / "apple/phase7g"
audit = []
for scene, number in [("mixed",101),("preventive",99),("healthy",100),
                      ("adaptive",100),("mixed",103),("emergency",101)]:
    rows=json.loads((root/f"worker_{scene}_{number}.json").read_text())
    apple=scene in ("mixed","healthy")
    assert len(rows)==25
    for i,r in enumerate(rows):
        assert r["shipment_number"]==number and r["scenario"]==scene
        assert r["product"]==("apple" if apple else "banana")
        assert r["mode"]==("replay" if apple else "dynamic")
        assert r["elapsed_seconds"]==i*5 and r["simulated_hours"]==i*3
        assert not r["fixed_masks"]
        assert ("apple_assessment" in r)==apple
        assert r["regions"]==sum(r["counts"].values())
        for key in ("air_c","target_c","decision","science","ripeness_pct"):
            assert (key in r)!=apple
        if not apple:
            assert math.isfinite(r["air_c"]) and 13.5<=r["target_c"]<=14
            assert r["science"]["version"]==2
    out=dict(scene=scene,shipment=number,mode=r["mode"],frames=len(rows),
             last_counts=r["counts"],max_processing_ms=max(x["timings_ms"]["total"] for x in rows))
    if apple:
        out.update(report=r["apple_report"])
    else:
        out.update(initial_c=rows[0]["air_c"],final_c=r["air_c"],target_c=r["target_c"],
                   decisions=sorted(set(x["decision"] for x in rows)))
    audit.append(out)
    print(scene,out["max_processing_ms"],out.get("final_c"),out.get("target_c"),out.get("decisions"))
assert audit[0]["report"]==audit[4]["report"]
(root/"summary_7h.json").write_text(json.dumps(audit,indent=2,allow_nan=False))
