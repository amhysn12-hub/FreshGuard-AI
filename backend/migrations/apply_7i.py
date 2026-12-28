"""Local migration gate. Only the isolated test schema is disposable."""
import subprocess
import sys
from importlib import import_module
from alembic import command
from alembic.config import Config
from alembic.migration import MigrationContext
from alembic.operations import Operations
from sqlalchemy import URL,create_engine
from tests.isolated_imports import isolated

rev = import_module("migrations.versions.0011_apple")


def rehearse(admin, schema):
    assert schema.startswith("fg5h_test_") and schema.isidentifier()
    with admin.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql(f"SET LOCAL search_path TO {schema}")
        assert db.exec_driver_sql("select current_schema()").scalar_one()==schema
        with Operations.context(MigrationContext.configure(db)):
            # create_all builds head. Reconstruct the previous revision locally.
            rev.downgrade()
            for step in (rev.upgrade,rev.downgrade,rev.upgrade):
                step()
        print("PASS isolated upgrade / downgrade / upgrade",flush=True)


def migrate(admin):
    with admin.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        db.exec_driver_sql("SET LOCAL lock_timeout='8s'")
        version="SELECT version_num FROM migration_meta.alembic_version"
        if db.exec_driver_sql(version).scalar_one()!="0010_science":
            raise RuntimeError("Unexpected current version")
        db.exec_driver_sql("LOCK TABLE monitoring_sessions,monitoring_readings,cooling_decisions IN ACCESS EXCLUSIVE MODE")
        totals="SELECT (SELECT count(*) FROM monitoring_sessions),(SELECT count(*) FROM monitoring_readings),(SELECT count(*) FROM cooling_decisions)"
        before=db.exec_driver_sql(totals).one()
        conf=Config("alembic.ini")
        conf.attributes["connection"]=db
        command.upgrade(conf,"0011_apple")
        assert db.exec_driver_sql(version).scalar_one()=="0011_apple"
        db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        assert db.exec_driver_sql(totals).one()==before
        db.exec_driver_sql("SELECT product,apple_assessment FROM monitoring_readings LIMIT 0")
    print("PASS committed 0011_apple, original row counts preserved",flush=True)


def run(admin):
    if not __debug__:raise RuntimeError("Assertions required")
    with admin.connect() as db:
        assert db.exec_driver_sql("select version_num from migration_meta.alembic_version").scalar_one()=="0010_science"
    with isolated(admin) as env:
        rehearse(admin,env["FG_TEST_SCHEMA"])
        subprocess.run([sys.executable,"-B","-m","pytest","-q","-p","no:cacheprovider",
                        "tests/test_monitoring.py","tests/test_notifications.py","tests/test_apple_policy.py","--tb=short"],env=env,check=True)
        subprocess.run([sys.executable,"-B","-u","-m","tests.accept_7i"],env=env,check=True,timeout=900)
    print("Test schema removed",flush=True)
    migrate(admin)


if __name__=="__main__":
    import tkinter as tk
    from tkinter import simpledialog
    window=tk.Tk()
    window.withdraw()
    window.attributes("-topmost",True)
    password=simpledialog.askstring("Fresh Guard 7I","PostgreSQL admin (postgres) on localhost\nTest isolated schema, then apply migration 0011 if tests pass",show="*",parent=window)
    window.destroy()
    if not password:raise SystemExit("Cancelled")
    admin=create_engine(URL.create("postgresql+psycopg",username="postgres",host="127.0.0.1",
                        port=5432,database="freshguard_db",password=password),hide_parameters=True)
    del password
    try:
        run(admin)
    finally:
        admin.dispose()
