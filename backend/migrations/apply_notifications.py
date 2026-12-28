"""Run from backend once for local 5I. Credentials are prompted in the console."""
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
        require(version in ("0006_import_requests", "0007_notifications"), "Expected 5H or 5I")
        config = Config("alembic.ini")
        config.attributes["connection"] = db
        command.upgrade(config, "0007_notifications")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        if version == "0006_import_requests":
            require(db.scalar(text("SELECT count(*) FROM notifications")) == 0, "Unexpected rows")
        require(db.scalar(text("SELECT has_table_privilege('notifications','INSERT') "
                               "AND has_column_privilege('notifications','read_at','UPDATE') "
                               "AND NOT has_column_privilege('notifications','recipient_id','UPDATE') "
                               "AND NOT has_table_privilege('notifications','DELETE,TRUNCATE')")),
                "Unexpected notification permissions")


    if test:
        from tests.isolated_imports import run
        return run(engine, phase="5i")
    return 0


if __name__ == "__main__":
    print("Fresh Guard | PostgreSQL | 5I notifications")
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
            Path("tests/.5i-result.log").write_text(str(traceback.extract_tb(exc.__traceback__)[-1])+
                " "+type(exc).__name__+" "+str(state),encoding="utf8")
        time.sleep(6)
        sys.exit({"28P01": 11, "23505": 12, "42501": 13}.get(state, 1))
    print("5I committed. Notification grants checked.")
    time.sleep(2)
    sys.exit(result)
