"""PostgreSQL integration tests. All test writes stay in rolled-back transactions."""
from uuid import UUID, uuid4

import pytest
from sqlalchemy import func, select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.database.connection import engine
from app.models.accounts import (User, Business, create_account, hash_password,
                                 verify_password, normalize_email, normalize_phone)
from tests.test_registry import BY_NUMBER, form

PASSWORD = "DemoPass!1234567"


@pytest.fixture
def db():
    with engine.connect() as conn:
        transaction = conn.begin()
        try:
            with Session(conn, join_transaction_mode="create_savepoint") as session:
                yield session
        finally:
            transaction.rollback()


@pytest.fixture(scope="module")
def encoded():
    return hash_password(PASSWORD)


def register(db, number="FGJO001", **changes):
    values = dict(email="  Trader@Example.org ", phone="0791234567", phone_country="JO",
                  password=PASSWORD, registry=form(BY_NUMBER[number]))
    return create_account(db, **(values | changes))


def raw_user(db, encoded, number="FGJO001", **changes):
    fields = dict(national_registry_id=UUID(BY_NUMBER[number]["person"]["id"]),
                  password_hash=encoded, email="demo@example.org", phone="+962791234567")
    user = User(**(fields | changes))
    db.add(user)
    db.flush()
    return user


def link(db, uid, number):
    db.add(Business(user_id=uid, commercial_registry_id=UUID(BY_NUMBER[number]["business"]["id"])))
    db.flush()


def test_account_pair(db):
    user, business = register(db)
    db.execute(text("SET CONSTRAINTS ALL IMMEDIATE"))
    assert user.id == business.user_id and user.is_active
    assert user.email == "trader@example.org" and user.phone == "+962791234567"
    assert user.created_at.tzinfo and business.created_at.tzinfo
    db.expire_all()
    assert verify_password(user.password_hash, PASSWORD)
    assert not verify_password(user.password_hash, PASSWORD + "x")
    assert str(user.national_registry_id) == BY_NUMBER["FGJO001"]["person"]["id"]
    assert str(business.commercial_registry_id) == BY_NUMBER["FGJO001"]["business"]["id"]


@pytest.mark.parametrize("number", BY_NUMBER)
def test_all_owners(db, encoded, number):
    # On a populated demo database, check the existing link and reject a second account.
    row = BY_NUMBER[number]
    owner_id = UUID(row["person"]["id"])
    existing = db.scalar(select(User.id).where(User.national_registry_id == owner_id))
    if existing is not None:
        assert row["person"]["is_active"] and row["business"]["status"] == "active"
        assert db.execute(select(Business.commercial_registry_id).where(
            Business.user_id == existing)).scalar_one() == UUID(row["business"]["id"])
        with pytest.raises(IntegrityError) as err, db.begin_nested():
            raw_user(db, encoded, number)
        assert err.value.orig.sqlstate == "23505"
        assert "national_registry_id" in err.value.orig.diag.constraint_name
        return
    user = raw_user(db, encoded, number)
    if number in {"FGJO901", "FGJO902", "FGJO903"}:
        with pytest.raises(IntegrityError) as err:
            link(db, user.id, number)
        assert err.value.orig.sqlstate == "23514"
    else:
        link(db, user.id, number)
        db.execute(text("SET CONSTRAINTS ALL IMMEDIATE"))


@pytest.mark.parametrize("number", ["FGJO901", "FGJO902", "FGJO903"])
def test_registration_rejected_before_insert(db, number):
    with pytest.raises(ValueError):
        register(db, number)


@pytest.mark.parametrize("number,email,phone,column", [
    ("FGJO001", "new@example.org", "0791234568", "national_registry_id"),
    ("FGJO002", "TRADER@example.org", "0791234568", "email"),
    ("FGJO002", "new@example.org", "+962791234567", "phone"),
])
def test_duplicate(db, number, email, phone, column):
    register(db)
    with pytest.raises(IntegrityError) as err:
        register(db, number, email=email, phone=phone)
    assert err.value.orig.sqlstate == "23505"
    assert column in err.value.orig.diag.constraint_name
    assert db.scalar(select(func.count()).select_from(User).where(
        User.email.in_(["trader@example.org", "new@example.org"]))) == 1


@pytest.mark.parametrize("fields,state", [
    (dict(password_hash=PASSWORD), "23514"), (dict(email="bad"), "23514"),
    (dict(phone="invalid"), "23514"), (dict(national_registry_id=uuid4()), "23503"),
    (dict(email=None), "23502"),
])
def test_invalid_columns(db, encoded, fields, state):
    with pytest.raises(IntegrityError) as err:
        raw_user(db, encoded, **fields)
    assert err.value.orig.sqlstate == state


@pytest.mark.parametrize("case", ["missing", "another_owner", "duplicate", "unknown_user"])
def test_invalid_pair(db, encoded, case):
    user = raw_user(db, encoded)
    with pytest.raises(IntegrityError) as err:
        if case == "missing":
            db.execute(text("SET CONSTRAINTS ALL IMMEDIATE"))
        elif case == "duplicate":
            link(db, user.id, "FGJO001")
            link(db, user.id, "FGJO001")
        else:
            link(db, user.id if case == "another_owner" else uuid4(), "FGJO002")
    assert err.value.orig.sqlstate == ("23505" if case == "duplicate" else "23514")


@pytest.mark.parametrize("value", ["A1"+"x"*12, "A1"+"x"*31, "a"*15, "A"*14+"1",
                                   "a"*14+"1", "Aa"*8, ""])
def test_password_policy(value):
    with pytest.raises(ValueError):
        hash_password(value)


def test_password_hash(encoded):
    assert encoded.startswith("$argon2id$") and PASSWORD not in encoded
    assert encoded != hash_password(PASSWORD)
    assert not verify_password("invalid", PASSWORD)
    assert verify_password(hash_password("A1!"+"x"*29), "A1!"+"x"*29)


@pytest.mark.parametrize("value", ["07912345678", "٠٧٩١٢٣٤٥٦٧", "abc", "+971501234567", ""])
def test_phone(value):
    with pytest.raises(ValueError):
        normalize_phone(value, "JO")


@pytest.mark.parametrize("value", ["invalid", "a@b", "two words@example.org", ""])
def test_email(value):
    with pytest.raises(ValueError):
        normalize_email(value)


def test_unsupported_country(db):
    with pytest.raises(ValueError):
        register(db, phone_country="US", phone="+12025550123")


@pytest.mark.parametrize("table", ["users", "businesses"])
def test_privileges(db, table):
    assert db.execute(text("""
        SELECT has_table_privilege(current_user,:t,'SELECT'),
               has_table_privilege(current_user,:t,'INSERT'),
               has_table_privilege(current_user,:t,'UPDATE,DELETE,TRUNCATE')
    """), {"t": table}).one() == (True, True, False)


@pytest.mark.parametrize("code", "SA AE KW QA BH OM JO PS SY LB IQ EG TR".split())
def test_mobile_examples(code):
    import phonenumbers as ph
    example = ph.example_number_for_type(code, ph.PhoneNumberType.MOBILE)
    value = ph.format_number(example, ph.PhoneNumberFormat.E164)
    assert normalize_phone(value, code) == value


def test_business_failure_undoes_account_insert(db):
    from sqlalchemy import event

    def change_owner_link(session, flush_context, instances):
        for record in session.new:
            if isinstance(record, Business):
                record.commercial_registry_id = UUID(BY_NUMBER["FGJO002"]["business"]["id"])

    event.listen(db, "before_flush", change_owner_link)
    try:
        with pytest.raises(IntegrityError) as err:
            register(db)
        assert err.value.orig.sqlstate == "23514"
        assert db.scalar(select(User.id).where(User.email == "trader@example.org")) is None
    finally:
        event.remove(db, "before_flush", change_owner_link)
    register(db)
    db.execute(text("SET CONSTRAINTS ALL IMMEDIATE"))
