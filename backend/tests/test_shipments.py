from datetime import datetime, timedelta, timezone
from uuid import uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from app.services import offers
from tests.test_auth import client
from tests.test_import_requests import scenario, submit, publish, NOW
from tests.test_notifications import items

DUE = datetime(2026, 12, 29, 21, tzinfo=timezone.utc)


def book(api, offer, seller, buyer):
    req = submit(api, offer, buyer)
    assert api.post(req+"/accept", headers=seller).status_code == 200
    data = api.get("/shipments/exports", headers=seller).json()["items"][0]
    assert data["request_id"] == req.split("/")[-1]
    return "/shipments/"+data["id"]


def history(api, path, viewer):
    return [e["event_type"] for e in api.get(path+"/events", headers=viewer).json()]


def test_shared_record_and_permissions(scenario):
    api, offer, seller, a, b, c = scenario
    submit(api, offer, b)
    path = book(api, offer, seller, a)
    x = api.get(path, headers=seller).json()
    y, = api.get("/shipments/imports", headers=a).json()["items"]
    assert x["id"] == y["id"] and x["code"] == y["code"] == f'FG-SH-{x["number"]}'
    assert x["company"] != y["company"] and x["merchant"] != y["merchant"]
    assert x["total_price"] == "6503.13" and x["quantity_tons"] == "12.5"
    assert x["status"] == y["status"] == "pending"
    assert x["can_cancel"] and x["can_dispatch"] and not y["can_cancel"] and not y["can_dispatch"]
    assert datetime.fromisoformat(y["scheduled_at"]) == DUE
    for user, exp, imp in [(seller,1,0), (a,0,1), (b,0,0), (c,0,0)]:
        assert api.get("/shipments/summary", headers=user).json() == {"exports":exp,"imports":imp,"account_total":exp+imp}
    for user in [b,c]:
        for route in [path, path+"/events"]:
            assert api.get(route, headers=user).status_code == 404
        for action in ["dispatch","deliver","cancel"]:
            assert api.post(path+"/"+action, headers=user).status_code == 404
    for user, action in [(seller,"deliver"), (a,"dispatch"), (a,"cancel")]:
        assert api.post(path+"/"+action, headers=user).status_code == 404
    assert api.post(path+"/deliver", headers=a).status_code == 409
    assert api.post(path+"/dispatch", headers=seller, json={"shipped_at":"2000"}).status_code == 422
    assert history(api, path, a) == ["created"]


def test_manual_dispatch_and_delivery(scenario, monkeypatch):
    api, offer, seller, a, b, c = scenario
    path = book(api, offer, seller, a)
    result = api.post(path+"/dispatch", headers=seller).json()
    assert result["status"] == "in_transit" and datetime.fromisoformat(result["shipped_at"]) == NOW
    assert api.get(path, headers=a).json()["can_deliver"]
    assert api.post(path+"/dispatch", headers=seller).status_code == 409
    assert api.post(path+"/cancel", headers=seller).status_code == 409
    monkeypatch.setattr(offers, "offer_time", lambda: DUE+timedelta(days=4))
    assert api.get(path, headers=a).json()["status"] == "in_transit"
    assert api.post(path+"/deliver", headers=a).json()["status"] == "delivered"
    assert api.post(path+"/deliver", headers=a).status_code == 409
    assert history(api, path, seller) == ["created","dispatched","delivered"]
    for user, kind in [(a,"shipment_dispatched"),(seller,"shipment_delivered")]:
        notice = items(api, user)[0]
        assert notice["type"] == kind and not notice["can_decide"]


def test_cancel_is_final(scenario, monkeypatch):
    api, offer, seller, a, b, c = scenario
    path = book(api, offer, seller, a)
    monkeypatch.setattr(offers, "offer_time", lambda: NOW+timedelta(minutes=1))
    assert api.post(path+"/cancel", headers=seller).json()["cancelled_at"]
    assert api.get(offer, headers=seller).json()["is_reserved"]
    assert api.post(offer+"/requests", headers=b, json={"confirmed":True}).status_code == 409
    assert all(item["id"] != offer.split("/")[-1] for item in api.get("/offers", headers=b).json()["items"])
    monkeypatch.setattr(offers, "offer_time", lambda: DUE+timedelta(days=1))
    for u in [a,seller]:
        assert api.get(path, headers=u).json()["status"] == "cancelled"
    for user, action in [(a,"deliver"),(seller,"cancel"),(seller,"dispatch")]:
        assert api.post(path+"/"+action, headers=user).status_code == 409
    assert history(api,path,a) == ["created","cancelled"]
    for user, direction in [(seller,"exports"),(a,"imports")]:
        counts = api.get("/shipments/summary", headers=user).json()
        assert counts["account_total"] == 0 and counts[direction] == 1
    assert items(api,a)[0]["type"] == "shipment_cancelled"


def test_midnight_boundary_and_late_cancel(scenario, monkeypatch):
    api, offer, seller, a, b, c = scenario
    path = book(api, offer, seller, a)
    monkeypatch.setattr(offers, "offer_time", lambda: DUE-timedelta(microseconds=1))
    assert api.get(path, headers=a).json()["status"] == "pending"
    monkeypatch.setattr(offers, "offer_time", lambda: DUE)
    assert api.post(path+"/cancel", headers=seller).status_code == 409
    assert api.post(path+"/dispatch", headers=seller).status_code == 409
    assert api.get(path, headers=a).json()["status"] == "in_transit"
    assert history(api,path,seller) == ["created","auto_dispatched"]
    assert sum(n["type"]=="shipment_dispatched" for n in items(api,a)) == 1


def test_first_action_after_downtime(scenario, monkeypatch):
    api, offer, seller, a, b, c = scenario
    path = book(api, offer, seller, a)
    monkeypatch.setattr(offers, "offer_time", lambda: DUE+timedelta(hours=9))
    data = api.post(path+"/deliver", headers=a).json()
    assert datetime.fromisoformat(data["shipped_at"]) == DUE
    assert data["delivered_at"] != data["shipped_at"]
    assert history(api,path,a) == ["created","auto_dispatched","delivered"]


def test_paging(scenario):
    api, offer, seller, a, b, c = scenario
    older = book(api, offer, seller, a)
    newer = book(api, publish(api,seller), seller, b)
    first = api.get("/shipments/exports?limit=1", headers=seller).json()
    assert newer.endswith(first["items"][0]["id"])
    second = api.get("/shipments/exports?before="+str(first["next_before"]), headers=seller).json()
    assert older.endswith(second["items"][0]["id"]) and second["next_before"] is None
    assert api.get("/shipments/imports?limit=0", headers=b).status_code == 422


def test_database_guards(scenario):
    api, offer, seller, a, b, c = scenario
    req = submit(api,offer,a)
    def invalid(expected):
        with pytest.raises(IntegrityError) as exc, api.conn.begin_nested():
            api.conn.execute(text("INSERT INTO shipments (id,request_id,created_at,updated_at) "
                                  "VALUES(:id,:req,now(),now())"),dict(id=uuid4(),req=req.split("/")[-1]))
        assert exc.value.orig.sqlstate == expected
    invalid("23503")
    assert api.post(req+"/accept", headers=seller).status_code == 200
    invalid("23505")
    with pytest.raises(IntegrityError), api.conn.begin_nested():
        api.conn.execute(text("UPDATE shipments SET status='delivered'"))
    assert not api.conn.scalar(text("SELECT has_table_privilege('shipment_events','DELETE,UPDATE')"))
