import asyncio

import httpx
from sqlalchemy import text
from sqlalchemy.exc import OperationalError

from app.api import health
from app.database.connection import engine
from app.main import app


def get(path):
    async def request():
        async with httpx.AsyncClient(
            transport=httpx.ASGITransport(app=app), base_url="http://test"
        ) as client:
            return await client.get(path)

    return asyncio.run(request())


def test_local_database_identity_and_privileges():
    with engine.connect() as db:
        row = db.execute(text("""
            SELECT current_database(), current_user, rolsuper, rolcreatedb,
                   rolcreaterole, rolreplication, rolbypassrls,
                   has_database_privilege(current_database(), 'CREATE'),
                   has_database_privilege(current_database(), 'TEMPORARY'),
                   has_schema_privilege('public', 'CREATE')
            FROM pg_roles WHERE rolname = current_user
        """)).one()
    assert tuple(row) == ("freshguard_db", "freshguard_app", *([False] * 8))


def test_health():
    response = get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "database": "connected"}


def test_connection_error_is_not_exposed(monkeypatch):
    def fail():
        raise OperationalError("query", {}, Exception("internal error"))

    monkeypatch.setattr(health, "check_database", fail)
    response = get("/health")
    assert response.status_code == 503
    assert response.json() == {"status": "unavailable", "database": "unavailable"}


def test_docs():
    response = get("/docs")
    assert response.status_code == 200
    assert "SwaggerUIBundle" in response.text
    assert "/openapi.json" in response.text
    schema = get("/openapi.json").json()
    assert schema["info"]["title"] == "Fresh Guard AI"
    assert {"200", "503"} <= schema["paths"]["/health"]["get"]["responses"].keys()
    error = schema["paths"]["/health"]["get"]["responses"]["503"]
    assert error["content"]["application/json"]["schema"]["$ref"].endswith("/Unavailable")
