"""Run from backend once for local 5C. Credentials are prompted in the console."""
from getpass import getpass
import sys
import time

from alembic import command
from alembic.config import Config
from sqlalchemy import URL, create_engine, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.pool import NullPool

from migrations.bootstrap_reference import require


def apply():
    url = URL.create("postgresql+psycopg", username="postgres", host="127.0.0.1",
                     port=5432, database="freshguard_db",
                     password=getpass("PostgreSQL admin password (hidden): "))
    engine = create_engine(url, poolclass=NullPool, hide_parameters=True,
                           connect_args={"connect_timeout": 6})
    with engine.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        require(db.scalar(text("SELECT current_database()")) == "freshguard_db", "Wrong database")
        require(db.execute(text("SELECT version_num FROM migration_meta.alembic_version"))
                .scalar_one() == "0002_registry", "Expected 5B")
        config = Config("alembic.ini")
        config.attributes["connection"] = db
        command.upgrade(config, "0003_accounts")
        with db.begin_nested() as probe:
            db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
            from app.models.accounts import create_account
            from sqlalchemy.orm import Session
            from tests.test_registry import BY_NUMBER, form
            from secrets import token_hex
            with Session(db, join_transaction_mode="create_savepoint") as session:
                create_account(session, registry=form(BY_NUMBER["FGJO001"]),
                               email="demo@example.org", phone="0791234567",
                               phone_country="JO", password="Fg1" + token_hex(10))
                session.execute(text("SET CONSTRAINTS ALL IMMEDIATE"))
                session.commit()
            probe.rollback()
        for name in ("users", "businesses"):
            require(db.scalar(text(f"SELECT count(*) FROM {name}")) == 0, "Probe remains")


if __name__ == "__main__":
    print("Fresh Guard | PostgreSQL | 5C accounts")
    try:
        apply()
    except Exception as exc:
        state = getattr(getattr(exc, "orig", None), "sqlstate", None)
        print("Stopped:", type(exc).__name__, state or "")
        if isinstance(exc, RuntimeError):
            print(str(exc))
        time.sleep(6)
        sys.exit({"28P01": 11, "23505": 12, "42501": 13}.get(state, 1))
    print("5C committed. Trial registration rolled back.")
    time.sleep(2)
