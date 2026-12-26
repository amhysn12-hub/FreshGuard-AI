"""One-time setup for an empty local Fresh Guard database. Run from backend."""
from getpass import getpass
from pathlib import Path
import sys
import time
from uuid import uuid4

from alembic import command
from alembic.config import Config
from sqlalchemy import URL, create_engine, inspect, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.pool import NullPool


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def verify_constraints(db):
    # Each attempt is rolled back, including any unexpected success.
    cases = (
        ("INSERT INTO currencies (code,name_en,name_ar,position) "
         "VALUES ('JOD','Sample','Sample',99)", "23505"),
        ("INSERT INTO countries (code,name_en,name_ar,position,phone_code,currency_code) "
         "VALUES ('ZZ','Sample','Sample',99,'999','XXX')", "23503"),
        ("INSERT INTO regions (id,country_code,name_en,name_ar,position) "
         "VALUES (:id,'ZZ','Sample','Sample',99)", "23503"),
        ("INSERT INTO regions (id,country_code,name_en,name_ar,position) "
         "VALUES (:id,'JO','Amman','Sample',99)", "23505"),
        ("INSERT INTO products (id,code,name_en,name_ar,image_key,position) "
         "VALUES (:id,'test','Sample','Sample','',99)", "23514"),
    )
    for stmt, expected in cases:
        try:
            with db.begin_nested():
                db.execute(text(stmt), {"id": uuid4()})
                raise RuntimeError("Invalid reference accepted")
        except IntegrityError as exc:
            require(exc.orig.sqlstate == expected, "Unexpected constraint error")


def bootstrap():
    url = URL.create("postgresql+psycopg", username="postgres", host="127.0.0.1",
                     port=5432, database="freshguard_db",
                     password=getpass("PostgreSQL admin password (hidden): "))
    engine = create_engine(url, poolclass=NullPool, hide_parameters=True,
                           connect_args={"connect_timeout": 6})
    with engine.begin() as db:
        require(db.scalar(text("SELECT current_database()")) == "freshguard_db", "Wrong database")
        require(not inspect(db).get_table_names(schema="public"), "Database already populated")
        db.exec_driver_sql("CREATE ROLE freshguard_migrator NOLOGIN NOINHERIT")
        db.exec_driver_sql("CREATE SCHEMA migration_meta AUTHORIZATION freshguard_migrator")
        db.exec_driver_sql("GRANT USAGE, CREATE ON SCHEMA public TO freshguard_migrator")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        config = Config(str(Path(__file__).resolve().parents[1] / "alembic.ini"))
        config.attributes["connection"] = db
        command.upgrade(config, "0001_reference")
        db.exec_driver_sql("GRANT USAGE ON SCHEMA migration_meta TO freshguard_app")
        db.exec_driver_sql("GRANT SELECT ON migration_meta.alembic_version TO freshguard_app")
        for table, expected in (("countries",13), ("regions",227), ("products",2), ("currencies",14)):
            require(db.scalar(text(f"SELECT count(*) FROM {table}")) == expected, table)
        verify_constraints(db)
    print("Reference migration committed. Five constraint checks passed.")


if __name__ == "__main__":
    print("Fresh Guard | local PostgreSQL | 5A reference data")
    try:
        bootstrap()
    except Exception as exc:
        state = getattr(getattr(exc, "orig", None), "sqlstate", None)
        print("Setup stopped:", type(exc).__name__, state or "")
        if isinstance(exc, RuntimeError):
            print(str(exc))
        time.sleep(6)
        sys.exit({"28P01": 11, "23505": 12, "42501": 13}.get(state, 1))
    time.sleep(3)
