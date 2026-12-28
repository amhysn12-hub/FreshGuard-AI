from datetime import timedelta
import json

import asyncio
import httpx
import pytest
from sqlalchemy import select, text
from sqlalchemy.orm import Session

from app.api.auth import database
from app.database.connection import engine
from app.main import app
from app.models.auth import AuthSession
from app.services import auth
from tests.test_registry import BY_NUMBER, form

LOGIN = {"email": "trader@example.org", "password": "DemoPassword!1234"}


def registration(number="FGJO001"):
    return dict(**LOGIN, registry=json.loads(json.dumps(form(BY_NUMBER[number]), default=str)),
                phone_country="JO", phone="0791234567")


class LocalAPI:
    def __init__(self, conn):
        self.conn = conn

    async def request(self, method, path, **kwargs):
        async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app),
                                     base_url="http://test") as http:
            return await http.request(method, path, **kwargs)

    def get(self, path, **kwargs):
        return asyncio.run(self.request("GET", path, **kwargs))

    def post(self, path, **kwargs):
        return asyncio.run(self.request("POST", path, **kwargs))


@pytest.fixture
def client():
    with engine.connect() as conn, conn.begin() as outer:
        def isolated():
            with Session(conn, join_transaction_mode="create_savepoint") as db:
                yield db
        app.dependency_overrides[database] = isolated
        try:
            yield LocalAPI(conn)
            conn.execute(text("SET CONSTRAINTS ALL IMMEDIATE"))
        finally:
            app.dependency_overrides.pop(database)
            outer.rollback()


def sign_in(client):
    response = client.post("/auth/login", json=LOGIN)
    assert response.status_code == 200
    assert response.headers["cache-control"] == "no-store"
    return response.json()


def start(client):
    response = client.post("/auth/register", json=registration())
    assert response.status_code == 201, response.text
    return sign_in(client)


def header(pair):
    return {"Authorization": "Bearer " + pair["access_token"]}


def refresh(client, pair):
    return client.post("/auth/refresh", json={"refresh_token": pair["refresh_token"]})


def test_flow(client):
    first = start(client)
    saved = client.conn.execute(select(AuthSession.access_digest, AuthSession.refresh_digest)
                                .where(AuthSession.access_digest == auth.digest(first["access_token"]))).one()
    assert saved.refresh_digest == auth.digest(first["refresh_token"])
    assert saved.access_digest != first["access_token"]
    second = sign_in(client)
    profile = client.get("/auth/me", headers=header(first)).json()
    assert profile["first_name"] == "Dana" and profile["email"] == LOGIN["email"]
    assert not {"password", "password_hash", "national_id", "refresh_token"} & profile.keys()
    renewed = refresh(client, first).json()
    assert renewed["session_expires_at"] == first["session_expires_at"]
    assert renewed["refresh_token"] != first["refresh_token"]
    assert renewed["access_token"] != first["access_token"]
    assert client.get("/auth/me", headers=header(renewed)).status_code == 200
    assert client.post("/auth/logout", headers=header(renewed)).status_code == 204
    assert client.get("/auth/me", headers=header(renewed)).status_code == 401
    assert refresh(client, renewed).status_code == 401
    assert client.get("/auth/me", headers=header(second)).status_code == 200


def test_expiration(client, monkeypatch):
    pair = start(client)
    base = auth.now()
    monkeypatch.setattr(auth, "now", lambda: base + timedelta(minutes=16))
    assert client.get("/auth/me", headers=header(pair)).status_code == 401
    result = refresh(client, pair)
    assert result.status_code == 200
    monkeypatch.setattr(auth, "now", lambda: base + timedelta(days=7))
    assert refresh(client, result.json()).status_code == 401


@pytest.mark.parametrize("number", ["FGJO901", "FGJO902", "FGJO903"])
def test_registry_failure(client, number):
    response = client.post("/auth/register", json=registration(number))
    assert response.status_code == 422 and response.json()["code"] == "registry_mismatch"


@pytest.mark.parametrize("field,value", [
    ("password", "Short1"), ("password", "A" * 20), ("password", "Aa1"*11),
    ("phone", "07912345678"), ("email", "bad"), ("phone_country", "US"),
    ("is_active", True), ("registry", {}), ("phone", "٠٧٩١٢٣٤٥٦٧"),
])
def test_invalid_input(client, field, value):
    response = client.post("/auth/register", json=registration() | {field: value})
    assert response.status_code == 422
    assert "input" not in response.json() and LOGIN["password"] not in response.text
    assert "Short1" not in response.text


@pytest.mark.parametrize("lang", ["ar", "en"])
def test_messages(client, lang):
    response = client.post("/auth/login", json=LOGIN, headers={"Accept-Language": lang})
    assert response.status_code == 401
    assert response.headers["content-language"] == lang
    assert response.json()["message"].isascii() == (lang == "en")
    assert LOGIN["password"] not in response.text


def test_duplicate(client):
    start(client)
    response = client.post("/auth/register", json=registration())
    assert response.status_code == 409 and response.json()["code"] == "duplicate"
    assert "INSERT" not in response.text


def test_missing_auth(client):
    assert client.get("/auth/me").status_code == 401
    assert client.post("/auth/logout").status_code == 401


def test_schema(client):
    schema = client.get("/openapi.json").json()
    assert client.get("/docs").status_code == 200
    for path in ("register", "login", "me", "refresh", "logout"):
        operation = schema["paths"]["/auth/"+path]["get" if path == "me" else "post"]
        assert bool(operation.get("security")) == (path in ("me", "logout"))


def test_storage_unavailable(client, monkeypatch):
    from sqlalchemy.exc import OperationalError

    def unavailable(*args):
        raise OperationalError("statement", {}, Exception("internal database info"))

    monkeypatch.setattr(auth, "login", unavailable)
    response = client.post("/auth/login", json=LOGIN)
    assert response.status_code == 503
    assert "internal database info" not in response.text


@pytest.mark.parametrize("field", ["email", "phone"])
def test_contact_duplicate(client, field):
    start(client)
    other = registration("FGJO002")
    if field == "email":
        other.update(phone="0791234568", email=LOGIN["email"].upper())
    else:
        other.update(email="another@example.org", phone="+962791234567")
    assert client.post("/auth/register", json=other).status_code == 409


def test_invalid_date(client):
    data = registration()
    data["registry"]["date_of_birth"] = "2000-02-31"
    response = client.post("/auth/register", json=data)
    assert response.status_code == 422
    assert response.json()["fields"] == ["registry.date_of_birth"]
