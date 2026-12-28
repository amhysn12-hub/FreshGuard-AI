"""Run from backend once for local 5J. Credentials are prompted in the console."""
from getpass import getpass
import sys
import time

from alembic import command
from alembic.config import Config
from sqlalchemy import URL, create_engine, text
from sqlalchemy.pool import NullPool

from migrations.bootstrap_reference import require


def apply(test=False):
    url = URL.create("postgresql+psycopg", username="postgres", host="127.0.0.1",
                     port=5432, database="freshguard_db",
                     password=getpass("PostgreSQL admin password (hidden): "))
    engine = create_engine(url, poolclass=NullPool, hide_parameters=True,
                           connect_args={"connect_timeout": 6})
    with engine.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        require(db.scalar(text("SELECT current_database()")) == "freshguard_db", "Wrong database")
        version = db.execute(text("SELECT version_num FROM migration_meta.alembic_version")).scalar_one()
        require(version in ("0007_notifications", "0008_shipments"), "Expected 5I or 5J")
        if version == "0007_notifications":
            require(not db.scalar(text("SELECT EXISTS(SELECT 1 FROM import_requests WHERE status='accepted')")),
                    "Accepted requests need migration")
        config = Config("alembic.ini")
        config.attributes["connection"] = db
        command.upgrade(config, "0008_shipments")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        if version == "0007_notifications":
            require(db.scalar(text("SELECT count(*) FROM shipments")) == 0, "Unexpected rows")
        require(db.scalar(text("SELECT has_table_privilege('shipments','INSERT') "
                               "AND has_column_privilege('shipments','shipped_at','UPDATE') "
                               "AND NOT has_column_privilege('shipments','request_id','UPDATE') "
                               "AND NOT has_table_privilege('shipments','DELETE,TRUNCATE')")),
                "Unexpected shipment permissions")
        require(db.scalar(text("SELECT has_table_privilege('shipment_events','INSERT') "
                               "AND NOT has_table_privilege('shipment_events','DELETE,UPDATE,TRUNCATE')")),
                "Unexpected event permissions")


    if test:
        from tests.isolated_imports import run
        return run(engine, phase="5j")
    return 0


if __name__ == "__main__":
    print("Fresh Guard | PostgreSQL | 5J shipments")
    try:
        result = apply('--test' in sys.argv)
    except Exception as exc:
        state = getattr(getattr(exc, "orig", None), "sqlstate", None)
        print("Stopped:", type(exc).__name__, state or "")
        if isinstance(exc, RuntimeError):
            print(str(exc))
        if '--test' in sys.argv:
            from pathlib import Path
            import traceback
            Path("tests/.5j-result.log").write_text(str(traceback.extract_tb(exc.__traceback__)[-1])+
                " "+type(exc).__name__+" "+str(state),encoding="utf8")
        time.sleep(6)
        sys.exit({"28P01": 11, "23505": 12, "42501": 13}.get(state, 1))
    print("5J committed. Shipment grants checked.")
    time.sleep(2)
    sys.exit(result)
