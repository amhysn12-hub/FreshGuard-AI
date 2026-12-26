from collections import Counter
from datetime import date
import json
from pathlib import Path
import re

import pytest
from sqlalchemy import select, text
from sqlalchemy.orm import Session

from app.database.connection import engine
from app.models.registry import CommercialRecord, NationalRecord, matches_registry
from tests import flutter_reference as flutter

ROWS = json.loads((Path(__file__).parents[1] / "migrations/data/0002_registry.json")
                  .read_text(encoding="utf8"))
BY_NUMBER = {row["business"]["registration_number"]: row for row in ROWS}
TODAY = date(2026, 12, 26)


@pytest.fixture(scope="module")
def db():
    with Session(engine) as session:
        yield session


def form(row):
    p, b = row["person"], row["business"]
    return dict(**{k: p[k] for k in ("nationality_code", "national_id", "first_name",
                "father_name", "grandfather_name", "family_name")},
                date_of_birth=date.fromisoformat(p["date_of_birth"]),
                **{k: b[k] for k in ("registration_country", "registration_number",
                   "company_name", "city", "business_type", "address")})


def test_database_matches_every_seed_field_and_is_read_only(db):
    for model, key in ((NationalRecord, "person"), (CommercialRecord, "business")):
        records = db.scalars(select(model)).all()
        assert len(records) == 133
        assert {str(r.id): {c.name: str(getattr(r, c.name)) for c in model.__table__.columns}
                for r in records} == {
            row[key]["id"]: {k: str(v) for k, v in row[key].items()} for row in ROWS}
        assert not db.scalar(text("SELECT has_table_privilege(current_user,:t,"
                                  "'INSERT,UPDATE,DELETE,TRUNCATE')"), {"t": model.__tablename__})


def test_distribution_and_flutter_fields():
    counts = Counter()
    for row in ROWS:
        data = form(row)
        code = data["nationality_code"]
        assert code == data["registration_country"]
        assert re.fullmatch("[0-9]{3,40}", data["national_id"])
        assert int(data["national_id"]) > 0
        if code in ("JO", "SA", "EG", "AE"):
            assert len(data["national_id"]) == dict(JO=10, SA=10, EG=14, AE=15)[code]
        for key in ("first_name", "father_name", "grandfather_name", "family_name", "city"):
            assert re.fullmatch("[A-Za-z ]{2,120}", data[key])
        assert re.fullmatch("[A-Z0-9]{1,100}", data["registration_number"])
        assert re.fullmatch("[A-Za-z0-9 ]{2,200}", data["company_name"])
        assert re.fullmatch("[A-Za-z0-9 ]{2,300}", data["address"])
        assert 0 <= data["business_type"] <= 5
        if not data["registration_number"].startswith("FGJO9"):
            counts[code] += 1
    assert counts == {code: 10 for code, *_ in flutter.countries()}


@pytest.mark.parametrize("number", BY_NUMBER)
def test_each_registry_pair(db, number):
    expected = number not in ("FGJO901", "FGJO902", "FGJO903")
    assert matches_registry(db, **form(BY_NUMBER[number]), on_date=TODAY) is expected


@pytest.mark.parametrize("key,value", [
    ("nationality_code", "SA"), ("national_id", "0000007002"), ("first_name", "Wrong"),
    ("father_name", "Wrong"), ("grandfather_name", "Wrong"), ("family_name", "Wrong"),
    ("date_of_birth", date(1999, 12, 31)), ("registration_country", "EG"),
    ("registration_number", "FGJO000"), ("company_name", "Other"), ("city", "Other"),
    ("address", "Other"), ("business_type", 5), ("business_type", True),
    ("date_of_birth", date(2010, 1, 1)), ("date_of_birth", date(1900, 1, 1)),
])
def test_mismatch(db, key, value):
    data = form(BY_NUMBER["FGJO001"])
    assert data[key] != value
    data[key] = value
    assert not matches_registry(db, **data, on_date=TODAY)


def test_valid_business_owned_by_another_trader(db):
    row = dict(BY_NUMBER["FGJO001"], business=BY_NUMBER["FGJO002"]["business"])
    assert not matches_registry(db, **form(row), on_date=TODAY)


@pytest.mark.parametrize("when,expected", [
    (date(2022, 12, 31), False), (date(2023, 1, 1), True),
    (date(2040, 12, 31), True), (date(2041, 1, 1), False),
])
def test_validity_boundaries(db, when, expected):
    assert matches_registry(db, **form(BY_NUMBER["FGJO001"]), on_date=when) is expected


def test_case_and_spacing(db):
    data = form(BY_NUMBER["FGJO001"])
    data["first_name"] = "  " + data["first_name"].upper()
    data["registration_number"] = " fgjo001 "
    assert matches_registry(db, **data, on_date=TODAY)
