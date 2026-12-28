import asyncio
from datetime import timedelta
from uuid import uuid4

from sqlalchemy import text

from app.services import offers
from tests.test_auth import client, header, LOGIN
from tests.test_import_requests import NOW, scenario, submit

ROOT = "/notifications"


def call(api, method, path, user, **kwargs):
    return asyncio.run(api.request(method, ROOT + path, headers=user, **kwargs))


def counts(api, user):
    data = api.get(ROOT + "/summary", headers=user).json()
    assert data["poll_seconds"] == 5
    return data["total"], data["unread"], data["pending"]


def items(api, user):
    return api.get(ROOT, headers=user).json()["items"]


def test_displayed_snapshot_and_second_session(scenario):
    api, offer, seller, a, b, c = scenario
    assert counts(api, seller) == (0, 0, 0)
    submit(api, offer, a)
    n, = items(api, seller)
    assert n["type"] == "request_received" and n["can_decide"] and not n["can_delete"]
    assert "buyer_phone" not in n
    path = "/" + n["id"]
    for _ in range(2):
        assert call(api, "GET", path, seller).json()["can_decide"]
    assert call(api, "DELETE", path, seller).status_code == 409
    submit(api, offer, b)
    assert counts(api, seller) == (2, 2, 2)
    assert call(api, "PATCH", "/read-all", seller, json={"ids": [n["id"]]*2}).json() == {"updated": 1}
    second = header(api.post("/auth/login", json=dict(LOGIN, email="phase5h0@example.org")).json())
    assert counts(api, second) == (2, 1, 2)
    page = api.get(ROOT+"?limit=1", headers=second).json()
    newest = page["items"][0]
    assert newest["read_at"] is None
    cursor = str(page["next_before"])
    older = api.get(ROOT+"?before="+cursor, headers=second).json()
    assert older["items"][0]["id"] == n["id"] and older["next_before"] is None
    for expected in (1, 0):
        assert call(api, "PATCH", "/"+newest["id"]+"/read", second).json() == {"updated": expected}
    assert counts(api, seller) == (2, 0, 2)


def test_rejection_and_reservation(scenario):
    api, offer, seller, a, b, c = scenario
    x, y, z = [submit(api, offer, u) for u in (a, b, c)]
    assert api.post(x+"/reject", headers=seller).status_code == 200
    assert api.post(y+"/accept", headers=seller).status_code == 200
    assert api.post(y+"/accept", headers=seller).status_code == 409
    for user, kind in [(a, "rejected"), (b, "accepted"), (c, "auto_rejected")]:
        n, = items(api, user)
        assert n["type"] == "request_"+kind
        assert not n["can_decide"] and n["can_delete"]
        assert counts(api, user) == (1, 1, 0)
    assert counts(api, seller) == (3, 3, 0)
    assert all(not row["can_decide"] for row in items(api, seller))


def test_cancellation_reapply_and_soft_delete(scenario):
    api, offer, seller, a, b, c = scenario
    path = submit(api, offer, a)
    assert api.post(path+"/cancel", headers=a).status_code == 200
    cancel, original = items(api, seller)
    assert cancel["type"] == "request_cancelled"
    assert original["request_status"] == "cancelled" and not original["can_decide"]
    assert submit(api, offer, a) != path
    assert counts(api, seller) == (3, 3, 1)
    target = "/"+original["id"]
    assert call(api, "DELETE", target, seller).status_code == 204
    assert counts(api, seller) == (2, 2, 1)
    assert call(api, "GET", target, seller).status_code == 404
    assert call(api, "DELETE", target, seller).status_code == 404
    assert api.conn.scalar(text("select deleted_at from notifications where id=:id"), {"id": original["id"]})
    assert api.get(path, headers=a).json()["status"] == "cancelled"


def test_expiry_boundary(scenario, monkeypatch):
    api, offer, seller, a, b, c = scenario
    submit(api, offer, a)
    monkeypatch.setattr(offers, "offer_time", lambda: NOW+timedelta(hours=48, microseconds=-1))
    assert counts(api, seller) == (1, 1, 1)
    monkeypatch.setattr(offers, "offer_time", lambda: NOW+timedelta(hours=48))
    assert counts(api, seller) == (1, 1, 0)
    assert counts(api, a) == (0, 0, 0)
    n, = items(api, seller)
    assert n["request_status"] == "expired" and not n["can_decide"]
    assert call(api, "DELETE", "/"+n["id"], seller).status_code == 204


def test_ownership_and_invalid_inputs(scenario):
    api, offer, seller, a, b, c = scenario
    submit(api, offer, a)
    n, = items(api, seller)
    path = "/"+n["id"]
    for method, url in [("GET", path), ("PATCH", path+"/read"), ("DELETE", path)]:
        assert call(api, method, url, a).status_code == 404
        assert call(api, method, url, b).status_code == 404
        assert call(api, method, url, {}).status_code == 401
    assert call(api, "PATCH", "/read-all", a, json={"ids":[n["id"]]}).json() == {"updated":0}
    assert counts(api, seller) == (1, 1, 1)
    for ids in ([], ["bad"], [str(uuid4())]*101):
        assert call(api, "PATCH", "/read-all", seller, json={"ids":ids}).status_code == 422
    assert api.get(ROOT+"?limit=0", headers=seller).status_code == 422
    assert api.get(ROOT+"?before=-1", headers=seller).status_code == 422
