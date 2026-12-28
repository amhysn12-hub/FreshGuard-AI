"""Destructive test data only in the isolated schema and its own media folder."""
import os
from pathlib import Path
import tempfile
from sqlalchemy import text
from app.database.connection import engine
from app.services import monitoring as m, offers
from app import monitor_worker as worker
from tests.test_auth import LocalAPI
from tests.test_import_requests import traders, publish, NOW
from tests.test_shipments import book
from tests.test_import_race import race


def check():
    schema = os.environ["FG_TEST_SCHEMA"]
    assert schema.startswith("fg5h_test_")
    with engine.connect() as db:
        assert db.scalar(text("SELECT current_schema()")) == schema
    offers.offer_time=lambda:NOW
    api=LocalAPI(None)
    seller,buyer,b,c=traders(api)
    paths={}
    for product in ("apple","apple","banana","banana","banana"):
        path=book(api,publish(api,seller,product=product),seller,buyer)
        root=path+"/monitoring"
        assert api.post(root+"/start",headers=buyer).status_code==409
        assert api.post(path+"/dispatch",headers=seller).status_code==200
        assert race(api,lambda:api.post(root+"/start",headers=seller),
                    lambda:api.post(root+"/start",headers=buyer))==[200,200]
        start=api.get(root,headers=seller).json()
        assert start["id"]==api.get(root,headers=buyer).json()["id"]
        assert start["product"]==product
        paths[start["scenario"]]=root
    assert len(paths)==5
    print("PASS concurrent starts and shared sessions", flush=True)

    # Planned interruption after eight committed readings. Restart from a fresh bridge.
    class Stop:
        def is_set(self):
            with engine.connect() as conn:
                return conn.scalar(text("select count(*) from monitoring_readings"))>=8
    worker.consume(paced=False,drain=True,stop=Stop())
    with engine.connect() as db:
        first=db.execute(text("select id,image_key from monitoring_readings")).all()
        assert len(first)==8
    print("PASS interrupted at 8",flush=True)
    worker.consume(paced=False,drain=True)
    with engine.connect() as db:
        all_rows=db.execute(text("select id,image_key from monitoring_readings")).all()
        assert len(all_rows)==125 and set(first)<=set(all_rows)
        assert db.scalar(text("select count(*) from cooling_decisions"))==75
        assert db.scalar(text("select count(*) from monitoring_sessions"))==5
    for scene,root in paths.items():
        res=api.get(root+"/report",headers=seller)
        assert res.status_code==200,(scene,res.status_code)
        data=res.json()
        assert data["status"]=="completed" and len(data["readings"])==25
        assert data["report"]==api.get(root+"/report",headers=buyer).json()["report"]
        assert api.post(root+"/start",headers=buyer).json()["id"]==data["id"]
        assert len(api.get(root+"/decisions",headers=seller).json()["items"])==25
        for user in (b,c):
            for suffix in ("","/alerts","/readings","/frames/0","/decisions","/report"):
                assert api.get(root+suffix,headers=user).status_code==404
            assert api.post(root+"/start",headers=user).status_code==404
        for i,r in enumerate(data["readings"]):
            assert r["elapsed_seconds"]==5*i and r["simulated_minutes"]==180*i
            jpeg=api.get(root+"/frames/"+str(i*5),headers=buyer)
            assert jpeg.status_code==200 and jpeg.content.startswith(b"\xff\xd8")
            if data["product"]=="apple":
                assert r["air_temperature"] is None and r["new_target"] is None and r["science"] is None
                assert r["detected_count"]==sum(r["disease_counts"].values())+r["uncertain_count"]
                assert data["labels"]["priority"]["ar"]!=data["labels"]["priority"]["en"]
            else:
                assert r["science"]["action"]==r["reason"] and r["apple_assessment"] is None
        if scene=="mixed":
            assert data["report"]["highest"]=="priority"
            assert r["apple_assessment"]["ratio"]==15/85
            assert [a["start_second"] for a in data["alerts"]]==[25,70,110]
        if scene=="healthy":
            assert data["report"]["highest"]=="observe" and not data["alerts"]
        print("PASS",scene,data["mode"],[a["type"] for a in data["alerts"]],flush=True)
    for user in (seller,buyer,b,c):
        types=[]
        url="/notifications"
        while url:
            page=api.get(url,headers=user).json()
            types.extend(n["type"] for n in page["items"])
            url="/notifications?before="+str(page["next_before"]) if page["next_before"] else None
        for kind in ("monitor_apple_watch","monitor_apple_review","monitor_apple_priority","monitor_hot","monitor_fault"):
            assert types.count(kind)==int(user in (seller,buyer)),(kind,types)
    print("PASS recipients, media and reports",flush=True)


if __name__=="__main__":
    with tempfile.TemporaryDirectory(dir=Path(__file__).resolve().parent,prefix="media_7i_") as folder:
        m.MEDIA=Path(folder)
        check()
