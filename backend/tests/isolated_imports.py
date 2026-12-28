"""Run from backend with python -m tests.isolated_imports. Disposable PostgreSQL schema."""
import os
from pathlib import Path
import subprocess
import sys
from uuid import uuid4

from sqlalchemy import text

from app.database.base import Base
from app.models import accounts, auth, import_request, notification, offer, reference, registry, shipment  # noqa: F401


from contextlib import contextmanager

@contextmanager
def isolated(admin):
    schema = "fg5h_test_" + uuid4().hex
    with admin.begin() as db:
        db.exec_driver_sql(f"CREATE SCHEMA {schema} AUTHORIZATION freshguard_migrator")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql(f"SET LOCAL search_path TO {schema}")
        Base.metadata.create_all(db, checkfirst=False)
        for name in ("currencies", "countries", "regions", "products",
                     "mock_national_registry", "mock_commercial_registry"):
            db.exec_driver_sql(f"INSERT INTO {schema}.{name} SELECT * FROM public.{name}")
        for name in ("check_demo_business","check_demo_account"):
            definition = db.scalar(text("SELECT pg_get_functiondef(to_regprocedure(:fn))"),
                                   {"fn": f"public.{name}()"})
            db.exec_driver_sql(definition.replace("public.", schema+"."))
        db.exec_driver_sql("CREATE TRIGGER check_business BEFORE INSERT OR UPDATE ON businesses "
                           "FOR EACH ROW EXECUTE FUNCTION check_demo_business()")
        db.exec_driver_sql("CREATE CONSTRAINT TRIGGER require_business AFTER INSERT ON users "
                           "DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION check_demo_account()")
        db.exec_driver_sql(f"GRANT USAGE ON SCHEMA {schema} TO freshguard_app")
        db.exec_driver_sql(f"GRANT SELECT ON ALL TABLES IN SCHEMA {schema} TO freshguard_app")
        db.exec_driver_sql("GRANT INSERT ON users,businesses,export_offers,auth_sessions,import_requests TO freshguard_app")
        db.exec_driver_sql("GRANT UPDATE(email,phone,password_hash,contact_city,contact_address,avatar) ON users TO freshguard_app")
        db.exec_driver_sql("GRANT UPDATE(access_digest,refresh_digest,access_until,revoked_at) "
                           "ON auth_sessions TO freshguard_app")
        db.exec_driver_sql("GRANT UPDATE(status,closed_at,close_reason) ON import_requests TO freshguard_app")
        db.exec_driver_sql("GRANT INSERT, UPDATE(read_at,deleted_at) ON notifications TO freshguard_app")
        db.exec_driver_sql("GRANT INSERT ON shipments, shipment_events TO freshguard_app")
        db.exec_driver_sql("GRANT UPDATE(status, updated_at, shipped_at, delivered_at, cancelled_at) ON shipments TO freshguard_app")
        db.exec_driver_sql("GRANT INSERT ON monitoring_sessions,monitoring_readings,cooling_decisions,monitoring_alerts TO freshguard_app")
        db.exec_driver_sql("GRANT UPDATE ON monitoring_sessions,monitoring_alerts TO freshguard_app")
    try:
        env = dict(os.environ, PGOPTIONS=f"-c search_path={schema}", FG_TEST_SCHEMA=schema)
        check = "from app.database.connection import engine; "+(
            "c=engine.connect(); assert c.exec_driver_sql('select current_schema()').scalar()=="+repr(schema))
        subprocess.run([sys.executable,"-B","-c",check],env=env,check=True)
        yield env
    finally:
        with admin.begin() as db:
            db.exec_driver_sql(f"DROP SCHEMA {schema} CASCADE")


def run(admin, phase="5h"):
    with isolated(admin) as env:
        args = [sys.executable,"-B","-X","utf8","-m","pytest","-q","-p","no:cacheprovider","--tb=short"]
        suites = [["--ignore=tests/test_import_race.py"], ["tests/test_import_race.py"]]
        results = []
        for suite in suites:
            result = subprocess.run(args + suite, env=env, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, encoding="utf8", timeout=180)
            results.append(result)
        report = "\n".join(r.stdout for r in results)
        Path(f"tests/.{phase}-result.log").write_text(report,encoding="utf8")
        return max(r.returncode for r in results)
