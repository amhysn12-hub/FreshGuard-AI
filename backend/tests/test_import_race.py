"""Requires the disposable schema from tests.isolated_imports."""
from concurrent.futures import ThreadPoolExecutor
import os
from threading import Barrier

import pytest
from sqlalchemy import event, text

from app.database.connection import engine
from app.services import offers
from tests.test_auth import LocalAPI
from tests.test_import_requests import publish, submit, traders, NOW


@pytest.fixture(scope="module")
def actors():
    schema = os.getenv("FG_TEST_SCHEMA", "")
    if not schema.startswith("fg5h_test_"):
        pytest.skip("Needs disposable database schema")
    with engine.connect() as db:
        assert db.scalar(text("select current_schema()")) == schema
    api = LocalAPI(None)
    return api, *traders(api)


def race(api, one, two):
    gate = Barrier(2, timeout=12)
    seen = set()

    def sync(conn, cursor, statement, params, context, many):
        if "pg_advisory_xact_lock" in statement:
            seen.add(conn.connection.driver_connection.info.backend_pid)
            gate.wait()

    event.listen(engine, "before_cursor_execute", sync)
    try:
        with ThreadPoolExecutor(max_workers=2) as pool:
            calls = [pool.submit(job) for job in (one,two)]
            responses = [job.result(timeout=25) for job in calls]
        assert len(seen) == 2
        return sorted(r.status_code for r in responses)
    finally:
        event.remove(engine, "before_cursor_execute", sync)


def test_competing_decisions(actors,monkeypatch):
    monkeypatch.setattr(offers,"offer_time",lambda:NOW)
    api,seller,a,b,c=actors
    offer=publish(api,seller)
    x,y,z=[submit(api,offer,buyer) for buyer in (a,b,c)]
    assert race(api,lambda:api.post(x+"/accept",headers=seller),
                lambda:api.post(y+"/accept",headers=seller)) == [200,409]
    states=api.get(offer+"/requests",headers=seller).json()["items"]
    assert sorted(r["status"] for r in states)==["accepted","rejected","rejected"]
    assert api.get(z,headers=c).json()["close_reason"]=="another_accepted"

    events = [n["type"] for user in (a,b,c)
              for n in api.get("/notifications", headers=user).json()["items"]
              if n["offer_id"] == offer.split("/")[-1]]
    assert sorted(events) == ["request_accepted", "request_auto_rejected", "request_auto_rejected"]


def test_competing_submissions_and_cancellation(actors,monkeypatch):
    monkeypatch.setattr(offers,"offer_time",lambda:NOW)
    api,seller,a,b,c=actors
    offer=publish(api,seller)
    def send():
        return api.post(offer+"/requests",headers=a,json={"confirmed":True})
    assert race(api,send,send)==[201,409]
    rows=api.get(offer+"/requests",headers=seller).json()["items"]
    assert len(rows)==1
    path="/import-requests/"+rows[0]["id"]
    assert race(api,lambda:api.post(path+"/accept",headers=seller),
                lambda:api.post(path+"/cancel",headers=a)) == [200,409]
    status=api.get(path,headers=a).json()["status"]
    assert status in ("accepted","cancelled")
    assert api.get(offer,headers=seller).json()["is_reserved"] == (status=="accepted")


def test_rollback_after_winner_write(actors,monkeypatch):
    from sqlalchemy.exc import OperationalError
    monkeypatch.setattr(offers,"offer_time",lambda:NOW)
    api,seller,a,b,c=actors
    offer=publish(api,seller)
    x=submit(api,offer,a)
    submit(api,offer,b)

    def fail_second_write(conn,cursor,statement,params,context,many):
        if statement.startswith("UPDATE import_requests") and "WHERE import_requests.offer_id" in statement:
            raise OperationalError("test",{},Exception("simulated failure"))

    event.listen(engine,"before_cursor_execute",fail_second_write)
    try:
        assert api.post(x+"/accept",headers=seller).status_code==503
    finally:
        event.remove(engine,"before_cursor_execute",fail_second_write)
    assert not api.get(offer,headers=seller).json()["is_reserved"]
    assert [r["status"] for r in api.get(offer+"/requests",headers=seller).json()["items"]]==["pending"]*2
    assert api.post(x+"/accept",headers=seller).status_code==200


def test_notification_failure_rolls_back_decision(actors, monkeypatch):
    from sqlalchemy.exc import OperationalError
    monkeypatch.setattr(offers, "offer_time", lambda: NOW)
    api, seller, a, b, c = actors
    offer = publish(api, seller)
    x, y = [submit(api, offer, user) for user in (a, b)]

    def fail_notice(conn, cursor, statement, params, context, many):
        if statement.startswith("INSERT INTO notifications"):
            raise OperationalError("test", {}, Exception("simulated failure"))

    event.listen(engine, "before_cursor_execute", fail_notice)
    try:
        assert api.post(x+"/accept", headers=seller).status_code == 503
    finally:
        event.remove(engine, "before_cursor_execute", fail_notice)
    for user, req in [(a,x),(b,y)]:
        assert api.get(req, headers=user).json()["status"] == "pending"
        assert not any(n["offer_id"] == offer.split("/")[-1]
                       for n in api.get("/notifications", headers=user).json()["items"])
    assert api.post(x+"/accept", headers=seller).status_code == 200


def test_competing_shipment_actions(actors, monkeypatch):
    from tests.test_shipments import book, history
    api, seller, a, b, c = actors
    monkeypatch.setattr(offers, "offer_time", lambda: NOW)
    path = book(api, publish(api, seller), seller, a)
    assert race(api, lambda: api.post(path+"/dispatch", headers=seller),
                lambda: api.post(path+"/cancel", headers=seller)) == [200,409]
    assert len(history(api,path,a)) == 2
    other = book(api, publish(api, seller), seller, b)
    assert api.post(other+"/dispatch", headers=seller).status_code == 200
    assert race(api, lambda: api.post(other+"/deliver", headers=b),
                lambda: api.post(other+"/deliver", headers=b)) == [200,409]
    assert history(api,other,seller) == ["created","dispatched","delivered"]


def test_background_worker_without_device(actors, monkeypatch):
    import asyncio
    from datetime import timedelta, datetime
    from tests.test_shipments import book, history, DUE
    from app.services import shipments
    api, seller, a, b, c = actors
    monkeypatch.setattr(offers, "offer_time", lambda: NOW)
    path = book(api, publish(api, seller), seller, c)
    monkeypatch.setattr(offers, "offer_time", lambda: DUE+timedelta(days=2))

    async def restart():
        stop = asyncio.Event()
        task = asyncio.create_task(shipments.scheduler(stop))
        try:
            for _ in range(100):
                await asyncio.sleep(0.04)
                with engine.connect() as db:
                    if db.scalar(text("SELECT shipped_at FROM shipments WHERE id=:id"),
                                 dict(id=path.split("/")[-1])) == DUE:
                        return
            pytest.fail("No automatic dispatch")
        finally:
            stop.set()
            await task

    asyncio.run(restart())
    shipments.sweep()
    assert history(api,path,c) == ["created", "auto_dispatched"]
    assert datetime.fromisoformat(api.get(path,headers=c).json()["shipped_at"]) == DUE


def test_failed_event_is_atomic(actors, monkeypatch):
    from sqlalchemy.exc import OperationalError
    from tests.test_shipments import history
    api, seller, a, b, c = actors
    monkeypatch.setattr(offers, "offer_time", lambda: NOW)
    offer = publish(api,seller)
    req = submit(api,offer,a)

    def fail(conn,cursor,statement,params,context,many):
        if statement.startswith("INSERT INTO shipment_events"):
            raise OperationalError("test", {}, Exception("simulated failure"))

    def fails(path):
        event.listen(engine, "before_cursor_execute", fail)
        try:
            assert api.post(path, headers=seller).status_code == 503
        finally:
            event.remove(engine, "before_cursor_execute", fail)

    fails(req+"/accept")
    assert api.get(req,headers=a).json()["status"] == "pending"
    assert api.post(req+"/accept",headers=seller).status_code == 200
    path = "/shipments/"+api.get("/shipments/exports",headers=seller).json()["items"][0]["id"]
    fails(path+"/dispatch")
    assert history(api,path,a) == ["created"]
    assert api.get(path,headers=a).json()["status"] == "pending"
    assert api.post(path+"/dispatch",headers=seller).status_code == 200
