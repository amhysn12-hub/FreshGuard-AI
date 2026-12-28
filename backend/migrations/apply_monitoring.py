"""Local migration and optional isolated acceptance test. Never store credentials."""
import sys
from getpass import getpass
import time
import subprocess
from sqlalchemy import create_engine, URL
from alembic import command
from alembic.config import Config
from tests.isolated_imports import isolated


def migrate(admin):
    with admin.begin() as conn:
        conn.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        conn.exec_driver_sql("SET LOCAL search_path TO public")
        conn.exec_driver_sql("SET LOCAL lock_timeout='8s'")
        version = conn.exec_driver_sql("SELECT version_num FROM migration_meta.alembic_version").scalar_one()
        if version not in ("0008_shipments", "0009_monitoring", "0010_science"):
            raise RuntimeError("Unexpected migration version")
        conf = Config("alembic.ini")
        conf.attributes["connection"] = conn
        command.upgrade(conf, "0010_science")
        conn.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        for table in ("monitoring_sessions","monitoring_readings","cooling_decisions","monitoring_alerts"):
            conn.exec_driver_sql(f"SELECT id FROM {table} LIMIT 0")


if __name__ == "__main__":
    url = URL.create("postgresql+psycopg", username="postgres", host="127.0.0.1",
                     port=5432, database="freshguard_db",
                     password=getpass("Fresh Guard 6G | PostgreSQL admin password (hidden): "))
    admin = create_engine(url, hide_parameters=True)
    try:
        migrate(admin)
        print("Migration OK.")
        if "--demo" in sys.argv:
            with isolated(admin) as env:
                print("Isolated test schema ready.")
                sys.exit(subprocess.call([sys.executable,"-B","-u","-m","tests.monitor_demo"],env=env))
    except Exception as exc:
        print(type(exc).__name__,getattr(getattr(exc,"orig",None),"sqlstate",""))
        time.sleep(8)
        raise SystemExit(1)

