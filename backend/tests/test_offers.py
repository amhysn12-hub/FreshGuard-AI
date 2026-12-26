"""Exercise real PostgreSQL through FastAPI, rolling every scenario back."""
from datetime import datetime, timedelta, timezone
from uuid import uuid4

import pytest
from sqlalchemy import text
from sqlalchemy.exc import IntegrityError

from tests.test_auth import client, registration, header

NOW = datetime(2026, 12, 26, 21, 30, tzinfo=timezone.utc)  # Dec 27 in Amman


def login(api, i):
    form = registration(f"FGJO00{i}")
    form.update(email=f"demo5f{i}@example.org", phone=f"077900050{i}")
    assert api.post("/auth/register", json=form).status_code == 201
    return header(api.post("/auth/login", json={k: form[k] for k in ("email", "password")}).json())


@pytest.fixture
def market(client, monkeypatch):
    h = login(client, 1)
    # Move publication time only, independent of the clock used for authentication.
    monkeypatch.setattr("app.services.offers.offer_time", lambda: NOW)
    return client, h


def payload(**extra):
    return dict(publication_key=str(uuid4()), confirmed=True, product="banana",
                origin="EG", packing="cartons", quantity_tons="12.5", price_per_ton="520.25",
                currency="JOD", departure="JO", from_region="Irbid", destination="SA",
                to_region="Riyadh", ship_date="2026-12-30", arrival_date="2027-01-01") | extra


def test_publication_and_retries(market):
    api, h = market
    body = payload()
    first = api.post("/offers", headers=h, json=body)
    assert first.status_code == 201, first.text
    item = first.json()
    assert item["code"].startswith("FG-OF-") and item["is_mine"]
    assert item["total_price"] == "6503.13" and item["transit_days"] == 2
    assert item["from_region_ar"] == "إربد" and item["to_region_ar"] == "الرياض"
    assert item["seller_name"] == "Dana Mansour" and item["company"] == "Demo Harvest JO 001"
    assert item["image_key"].endswith("/banana.png")
    assert not {"email","phone","national_id","publication_key"} & item.keys()
    assert datetime.fromisoformat(item["expires_at"]) == NOW + timedelta(hours=48)
    retry = api.post("/offers", headers=h, json=body)
    assert retry.status_code == 200 and retry.json() == item
    for field in ("quantity_tons", "price_per_ton"):
        conflict = api.post("/offers", headers=h, json=body | {field:"20"})
        assert conflict.status_code == 409 and conflict.json()["code"] == "publication_conflict"
    assert api.get("/offers/mine", headers=h).json()["items"] == [item]


def test_two_sellers_and_expiry(market, monkeypatch):
    api, a = market
    b = login(api, 2)
    body = payload()
    first = api.post("/offers", headers=a, json=body).json()
    path = "/offers/" + first["id"]
    assert not api.get(path, headers=b).json()["is_mine"]
    assert not api.get("/offers/mine", headers=b).json()["items"]
    second = api.post("/offers", headers=b, json=body).json()
    assert second["id"] != first["id"]
    assert second["seller_id"] != first["seller_id"]
    assert api.get("/offers/mine", headers=a).json()["items"] == [first]
    visible = {r["id"]: r["is_mine"] for r in api.get("/offers", headers=b).json()["items"]}
    assert visible[first["id"]] is False and visible[second["id"]] is True
    end = NOW + timedelta(hours=48)
    monkeypatch.setattr("app.services.offers.offer_time", lambda: end - timedelta(microseconds=1))
    assert api.get(path, headers=b).json()["status"] == "active"
    monkeypatch.setattr("app.services.offers.offer_time", lambda: end)
    assert not {first["id"], second["id"]} & {item["id"] for item in api.get("/offers", headers=b).json()["items"]}
    assert api.get(path, headers=b).status_code == 404
    assert api.get(path, headers=a).json()["status"] == "expired"
    assert api.get("/offers/mine", headers=b).json()["items"][0]["status"] == "expired"
    retry = api.post("/offers", headers=a, json=body)
    assert retry.status_code == 200 and retry.json()["status"] == "expired"


def test_price_and_quantity(market):
    api, h = market
    for qty, price, expected in [
        ("10.499","0.01","0.1"), ("10.500","0.01","0.11"), ("10.15","0.10","1.02"),
        ("40.000","1000000.00","40000000"), ("10","520.00","5200"),
    ]:
        row = api.post("/offers", headers=h, json=payload(quantity_tons=qty,price_per_ton=price)).json()
        assert row["total_price"] == expected
        assert not row["price_per_ton"].endswith(".00")
    for field, invalid in [
        ("quantity_tons", ["9.999","40.001","10.1234","10.0000",10.5]),
        ("price_per_ton", ["1000000.01","0.001","12.000",2.0])
    ]:
        for value in [*invalid, "0", "-10", "١٢", "۱۲", "1,500", " 10", "", "NaN", "1e2", "10.", True]:
            result = api.post("/offers", headers=h, json=payload(**{field:value}))
            assert result.status_code == 422, (field, value)
            assert field in result.json()["fields"]


def test_invalid_inputs(market):
    api, h = market
    for change in [
        dict(confirmed=False), dict(confirmed=1), dict(product="pear"), dict(packing="loose"),
        dict(origin="US"), dict(currency="EUR"), dict(from_region="Riyadh"), dict(to_region="Irbid"),
        dict(destination="JO",to_region="Amman"), dict(departure="ZZ"), dict(destination="ZZ"),
        dict(ship_date="2026-12-29"), dict(ship_date="2026-12-26"), dict(ship_date=0),
        dict(ship_date="2027-03-28",arrival_date="2027-03-29"),dict(arrival_date="2026-12-29"),
        dict(arrival_date="2027-01-30"), dict(arrival_date="2027-02-30"), dict(ship_date="2026-12-30T00:00:00"),
        dict(total_price="5"), dict(expires_at="2028-01-01"), dict(seller_id=str(uuid4())),
        dict(is_draft=True),dict(image_key="file"),dict(publication_key="bad")
    ]:
        result = api.post("/offers", headers=h, json=payload(**change))
        assert result.status_code == 422, change
        assert result.headers["content-language"] == "ar"
    assert api.get("/offers/mine", headers=h).json()["items"] == []


def test_market_lists(market):
    api, h = market
    currencies = api.conn.execute(text("SELECT code FROM currencies")).scalars().all()
    assert len(currencies) == 14
    for i, currency in enumerate(currencies):
        body = payload(product="apple",packing=["crates","other","cartons"][i%3],
                       currency=currency, ship_date="2027-03-27",
                       arrival_date="2027-04-26" if i else "2027-03-27")
        response = api.post("/offers", headers=h, json=body)
        assert response.status_code == 201, response.text
        assert response.json()["transit_days"] == (30 if i else 0)
        assert response.json()["image_key"].endswith("/apple.png")
    page = api.get("/offers/mine?limit=5", headers=h).json()
    rest = api.get(f"/offers/mine?before={page['next_before']}",headers=h).json()
    assert len(page["items"]) == 5 and len(rest["items"]) == 9
    assert rest["next_before"] is None
    assert [r["currency"] for r in page["items"]+rest["items"]] == currencies[::-1]
    for query in ("limit=0","limit=101","before=-1"):
        assert api.get("/offers?"+query,headers=h).status_code == 422
    for lang in ("ar","en"):
        result = api.get("/offers/"+str(uuid4()),headers=h|{"Accept-Language":lang})
        assert result.status_code == 404 and result.headers["content-language"] == lang


def test_access(client):
    for path in ("/offers","/offers/mine","/offers/"+str(uuid4())):
        assert client.get(path).status_code == 401
    assert client.post("/offers",json=payload()).status_code == 401
    paths = client.get("/openapi.json").json()["paths"]
    assert not any("draft" in path for path in paths)


def test_database_constraints(market):
    api,h = market
    source = uuid4()
    assert api.post("/offers",headers=h,json=payload(publication_key=str(source))).status_code == 201
    cols = "seller_id,seller_name,company,product,origin,packing,departure,from_region,destination,to_region,ship_date,arrival_date,currency,quantity_tons,price_per_ton,published_at,expires_at"
    for field,expr,state in [
        ("to_region","'Amman'","23503"),("quantity_tons","40.001","23514"),
        ("price_per_ton","12.345","23514"),("ship_date","arrival_date + 1","23514"),
        ("expires_at","published_at + interval '24 hours'","23514"),
        ("currency","'EUR'","23503"), ("packing","'bags'","23514"),
    ]:
        projection = ",".join(expr if name==field else name for name in cols.split(","))
        with pytest.raises(IntegrityError) as err, api.conn.begin_nested():
            api.conn.execute(text(f"INSERT INTO export_offers (id,publication_key,{cols}) "
                                  f"SELECT :id,:key,{projection} FROM export_offers WHERE publication_key=:source"),
                             dict(id=uuid4(), key=uuid4(), source=source))
        assert err.value.orig.sqlstate == state

def test_all_markets(market):
    api, h = market
    regions = api.conn.execute(text("SELECT country_code, name_en, name_ar FROM regions "
                                    "WHERE position=1 ORDER BY country_code")).all()
    assert len(regions) == 13
    for i, (code, name, arabic) in enumerate(regions):
        dest, target, target_ar = regions[i-1]
        data = payload(origin=code, departure=code, from_region=name, destination=dest, to_region=target)
        response = api.post("/offers", headers=h, json=data)
        assert response.status_code == 201
        result = response.json()
        assert (result["from_region_ar"], result["to_region_ar"]) == (arabic, target_ar)


def test_missing_fields_and_permissions(market):
    api, h = market
    for field in payload():
        data = payload()
        del data[field]
        error = api.post("/offers", headers=h, json=data)
        assert error.status_code == 422 and field in error.json()["fields"]
    assert not api.conn.scalar(text("SELECT has_table_privilege('export_offers','UPDATE,DELETE,TRUNCATE')"))
