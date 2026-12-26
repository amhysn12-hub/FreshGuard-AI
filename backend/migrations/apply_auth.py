"""Run from backend once for local 5D. Credentials are prompted in the console."""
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
                .scalar_one() == "0003_accounts", "Expected 5C")
        config = Config("alembic.ini")
        config.attributes["connection"] = db
        command.upgrade(config, "0004_auth")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        require(db.scalar(text("SELECT count(*) FROM auth_sessions")) == 0, "Unexpected rows")
        require(db.scalar(text("SELECT has_column_privilege('auth_sessions','revoked_at','UPDATE') "
                               "AND NOT has_column_privilege('auth_sessions','user_id','UPDATE')")),
                "Invalid session permissions")


if __name__ == "__main__":
    print("Fresh Guard | PostgreSQL | 5D auth")
    try:
        apply()
    except Exception as exc:
        state = getattr(getattr(exc, "orig", None), "sqlstate", None)
        print("Stopped:", type(exc).__name__, state or "")
        if isinstance(exc, RuntimeError):
            print(str(exc))
        time.sleep(6)
        sys.exit({"28P01": 11, "23505": 12, "42501": 13}.get(state, 1))
    print("5D committed. Session grants checked.")
    time.sleep(2)
