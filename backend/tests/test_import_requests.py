"""API scenarios run in a rollback transaction. The race suite uses a disposable schema."""
from datetime import timedelta
from uuid import uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from tests.test_auth import client, registration, header
from tests.test_offers import NOW, payload
from app.services import offers


def traders(api):
    result = []
    for i, number in enumerate(("FGAE007", "FGJO006", "FGJO007", "FGJO008")):
        form = registration(number)
        form.update(email=f"phase5h{i}@example.org", phone=f"077910050{i}")
        assert api.post("/auth/register", json=form).status_code == 201
        login = api.post("/auth/login", json={k: form[k] for k in ("email", "password")})
        assert login.status_code == 200
        result.append(header(login.json()))
    return result


def publish(api, seller, **changes):
    values = dict(departure="AE", from_region="Dubai", destination="JO", to_region="Amman")
    result = api.post("/offers", headers=seller, json=payload(**(values | changes)))
    assert result.status_code == 201, result.text
    return "/offers/" + result.json()["id"]


def submit(api, offer, buyer):
    result = api.post(offer+"/requests", headers=buyer, json={"confirmed": True})
    assert result.status_code == 201, result.text
    return "/import-requests/" + result.json()["id"]


@pytest.fixture
def scenario(client, monkeypatch):
    monkeypatch.setattr(offers, "offer_time", lambda: NOW)
    seller, a, b, c = traders(client)
    return client, publish(client, seller), seller, a, b, c


def test_whole_shipment(scenario, monkeypatch):
    api, offer, seller, a, b, c = scenario
    requests = [submit(api, offer, buyer) for buyer in (a, b, c)]
    first, second, third = requests
    pending = api.get(offer, headers=a).json()
    assert pending["can_cancel"] and not pending["can_request"]
    assert pending["request_count"] is None and pending["my_request_status"] == "pending"
    assert pending["my_request_id"] == first.split("/")[-1]
    assert api.get(offer, headers=seller).json()["request_count"] == 3
    received = api.get("/import-requests/received?limit=2", headers=seller).json()
    assert len(received["items"]) == 2 and received["next_before"]
    assert len(api.get("/import-requests/received?before="+str(received["next_before"]),
                       headers=seller).json()["items"]) == 1
    assert len(api.get(offer+"/requests", headers=seller).json()["items"]) == 3
    info = api.get(first, headers=seller).json()
    assert info["can_decide"] and info["buyer_country"] == "JO"
    assert info["buyer_phone"] == "+962779100501" and info["buyer_company"] == "Demo Harvest JO 006"
    assert info["offer"]["quantity_tons"] == "12.5" and info["offer"]["total_price"] == "6503.13"
    assert not {"email", "national_id", "password_hash"} & info.keys()
    result = api.post(first+"/accept", headers=seller)
    assert result.status_code == 200 and result.json()["status"] == "accepted"
    for path, buyer in ((second,b),(third,c)):
        rejected = api.get(path, headers=buyer).json()
        assert rejected["status"] == "rejected" and rejected["close_reason"] == "another_accepted"
        assert rejected["closed_at"] == result.json()["closed_at"]
        assert api.post(path+"/accept", headers=seller).status_code == 409
    for viewer in (seller,a,b,c):
        assert offer.split("/")[-1] not in {r["id"] for r in api.get("/offers",headers=viewer).json()["items"]}
    assert api.get(offer,headers=a).status_code == 404
    assert api.get(first,headers=a).json()["status"] == "accepted"
    assert api.post(first+"/cancel",headers=a).status_code == 409
    assert api.post(first+"/reject",headers=seller).status_code == 409
    assert api.post(first+"/accept",headers=seller).status_code == 409
    assert api.post(offer+"/requests",headers=c,json={"confirmed":True}).json()["code"]=="offer_reserved"
    monkeypatch.setattr(offers, "offer_time", lambda: NOW+timedelta(days=4))
    mine = api.get("/offers/mine",headers=seller).json()["items"][0]
    assert mine["status"] == "reserved" and mine["is_reserved"]
    assert api.get(first,headers=a).json()["status"] == "accepted"


def test_reapply_only_after_cancellation(scenario):
    api, offer, seller, a, b, c = scenario
    old = submit(api,offer,a)
    assert api.post(offer+"/requests",headers=a,json={"confirmed":True}).status_code == 409
    assert api.post(old+"/cancel",headers=a).json()["status"] == "cancelled"
    assert api.post(old+"/cancel",headers=a).status_code == 409
    assert api.post(old+"/accept",headers=seller).status_code == 409
    assert api.get(offer,headers=a).json()["can_request"]
    assert api.get(offer,headers=seller).json()["request_count"] == 0
    new = submit(api,offer,a)
    assert old != new
    assert api.post(old+"/reject",headers=seller).status_code == 409
    assert api.post(new+"/reject",headers=seller).json()["close_reason"] == "seller_rejected"
    assert api.post(offer+"/requests",headers=a,json={"confirmed":True}).status_code == 409
    assert not api.get(offer,headers=a).json()["can_request"]
    assert [r["status"] for r in api.get("/import-requests/mine",headers=a).json()["items"]] == [
        "rejected","cancelled"]
    assert api.get(offer,headers=b).json()["can_request"]
    assert api.post(submit(api,offer,b)+"/accept",headers=seller).status_code == 200
    assert api.get(new,headers=a).json()["close_reason"] == "seller_rejected"


def test_access_and_input(scenario):
    api, offer, seller, a, b, c = scenario
    path = offer+"/requests"
    valid = {"confirmed":True}
    assert api.post(path,json=valid).status_code == 401
    assert api.post(path,headers=seller,json=valid).json()["code"] == "own_offer"
    for invalid in ({},{"confirmed":False},{"confirmed":1},{"confirmed":"true"},
                    valid|{"buyer_id":str(uuid4())},valid|{"price_per_ton":"1"},
                    valid|{"quantity_tons":"10"},valid|{"status":"accepted"}):
        assert api.post(path,headers=a,json=invalid).status_code == 422
    foreign = publish(api,seller,destination="SA",to_region="Riyadh")
    assert not api.get(foreign,headers=a).json()["can_request"]
    for lang in ("ar","en"):
        denied = api.post(foreign+"/requests",headers=a|{"Accept-Language":lang},json=valid)
        assert denied.status_code == 403 and denied.json()["code"]=="wrong_destination"
        assert denied.headers["content-language"]==lang
    request = submit(api,offer,a)
    assert api.get(path,headers=a).status_code == 404
    assert api.get(request,headers=b).status_code == 404
    assert api.get("/import-requests/received",headers=b).json()["items"] == []
    for who, action in [(b,"cancel"),(seller,"cancel"),(a,"accept"),(c,"reject")]:
        assert api.post(request+"/"+action,headers=who).status_code == 404
    for action in ("accept","reject","cancel"):
        assert api.post(request+"/"+action).status_code == 401
    assert api.post(request+"/accept",headers=seller,json={"buyer_id":"wrong"}).status_code==422
    assert api.get(request,headers=a).json()["status"] == "pending"
    assert api.get("/import-requests/mine?limit=0",headers=a).status_code==422
    assert api.get("/import-requests/"+str(uuid4()),headers=a).status_code==404
    assert api.post("/offers/"+str(uuid4())+"/requests",headers=a,json=valid).status_code==404


def test_exact_expiry(scenario,monkeypatch):
    api, offer, seller, a, b, c = scenario
    end=NOW+timedelta(hours=48)
    monkeypatch.setattr(offers,"offer_time",lambda:end-timedelta(microseconds=1))
    request = submit(api,offer,a)
    assert api.get(request,headers=seller).json()["can_decide"]
    monkeypatch.setattr(offers,"offer_time",lambda:end)
    for action,who in [("accept",seller),("reject",seller),("cancel",a)]:
        assert api.post(request+"/"+action,headers=who).status_code == 409
    assert api.post(offer+"/requests",headers=b,json={"confirmed":True}).status_code==409
    expired=api.get(request,headers=seller).json()
    assert expired["status"]=="expired" and not expired["can_decide"]
    assert expired["closed_at"]==expired["expires_at"]
    assert api.get("/import-requests/mine",headers=a).json()["items"][0]["status"]=="expired"


def test_constraints(scenario):
    api, offer, seller, a, b, c = scenario
    first = submit(api,offer,a).split("/")[-1]
    second = submit(api,offer,b).split("/")[-1]
    assert not api.conn.scalar(text("SELECT has_column_privilege('import_requests','buyer_id','UPDATE')"))
    with pytest.raises(IntegrityError) as exc, api.conn.begin_nested():
        api.conn.execute(text("UPDATE import_requests SET status='cancelled' WHERE id=:id"),{"id":first})
    assert exc.value.orig.sqlstate == "23514"
    with pytest.raises(IntegrityError) as exc, api.conn.begin_nested():
        api.conn.execute(text("""INSERT INTO import_requests
            (id,offer_id,buyer_id,buyer_name,buyer_country,buyer_phone,buyer_company,created_at)
            SELECT :new,offer_id,buyer_id,buyer_name,buyer_country,buyer_phone,buyer_company,created_at
            FROM import_requests WHERE id=:id"""),{"new":uuid4(),"id":first})
    assert exc.value.orig.diag.constraint_name == "uq_request_non_cancelled"
    with pytest.raises(IntegrityError) as exc, api.conn.begin_nested():
        api.conn.execute(text("""UPDATE import_requests SET status='accepted',
            closed_at=created_at,close_reason='seller_accepted' WHERE id IN (:a,:b)"""),dict(a=first,b=second))
    assert exc.value.orig.diag.constraint_name == "uq_request_winner"
