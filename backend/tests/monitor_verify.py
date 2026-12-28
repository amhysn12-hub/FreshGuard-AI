"""Simulate losing a consumer after 2 readings and resuming the same shipment."""
import os
from threading import Event
from sqlalchemy import text
from app.database.connection import engine
from app.services import offers
from app.monitor_worker import consume
from tests.test_import_requests import NOW, publish
from tests.test_auth import LocalAPI, header, LOGIN
from tests.test_shipments import book


def verify():
    with engine.connect() as db:
        assert db.scalar(text("select current_schema()")) == os.environ["FG_TEST_SCHEMA"]
    api = LocalAPI(None)
    offers.offer_time = lambda: NOW
    def login(i):
        return header(api.post("/auth/login",json=dict(LOGIN,email=f"phase5h{i}@example.org")).json())
    seller, buyer = login(0), login(1)
    path = book(api,publish(api,seller),seller,buyer)
    assert api.post(path+"/dispatch",headers=seller).status_code == 200
    root = path+"/monitoring"
    initial = api.post(root+"/start",headers=buyer).json()
    import app.monitor_worker as manager
    original = manager.persist
    stop = Event()
    def interrupt(db,sid,row,jpeg):
        original(db,sid,row,jpeg)
        if row["elapsed_seconds"] == 5:
            stop.set()
    manager.persist = interrupt
    try:
        consume(stop=stop,drain=True)
    finally:
        manager.persist = original
    result = api.get(root,headers=seller).json()
    assert result["status"]=="running" and len(result["readings"])==2
    assert api.post(path+"/deliver",headers=buyer).status_code==200
    assert api.post(root+"/start",headers=seller).json()["id"]==initial["id"]
    print("resume after 2 readings and delivery",flush=True)
    consume(paced=False,drain=True)
    final=api.get(root+"/report",headers=buyer).json()
    assert final["id"]==initial["id"] and final["readings"][:2]==result["readings"]
    assert [r["elapsed_seconds"] for r in final["readings"]]==list(range(0,121,5))
    print("RESUME OK",flush=True)


if __name__=="__main__":
    verify()

