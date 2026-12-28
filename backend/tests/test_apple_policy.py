from copy import deepcopy
import pytest
from app.services.apple_monitoring import validated, report

def sample():
    return dict(counts={"Healthy":70,"Anthracnose":6,"Black Pox":9,"Powdery Mildew":0,"uncertain":1},
                regions=86,mode="replay",apple_assessment=dict(version=1,known=85,suspected=15,
                ratio=15/85,quality="ok",status="watch",event="watch",action="inspect_frame"))


def test_recompute():
    row=sample()
    previous=validated(row,None)
    with pytest.raises(ValueError):
        validated(row,previous)
    row["apple_assessment"].update(status="priority",event="priority",action="prioritize_inspection")
    current=validated(row,previous)
    row["apple_assessment"]["event"]=""
    assert validated(row,current)["event"]==""


@pytest.mark.parametrize("change",[
    {"regions":85}, {"mode":"dynamic"}, {"target_c":14},
    {"counts":dict(sample()["counts"],Healthy=-1)},
    {"counts":dict(sample()["counts"],uncertain=True)},
    {"apple_assessment":dict(sample()["apple_assessment"],ratio=0)},
])
def test_invalid(change):
    with pytest.raises(ValueError):
        validated(sample()|change,None)


def test_empty():
    a=sample()
    a.update(regions=0,counts=dict.fromkeys(a["counts"],0))
    a["apple_assessment"].update(quality="insufficient",status="unknown",known=0,suspected=0,
                                 ratio=None,event="unknown",action="check_view")
    decision=validated(a,None)
    assert report([dict(elapsed_seconds=0,quality_status="insufficient",apple_assessment=decision)])["peak"] is None
