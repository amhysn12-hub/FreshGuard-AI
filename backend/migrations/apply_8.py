"""Gated local tests. The admin connection remains in the parent only."""
import shutil,sys,subprocess,time
from pathlib import Path
from importlib import import_module
from sqlalchemy import create_engine,URL
from alembic.migration import MigrationContext
from alembic.operations import Operations
from alembic.config import Config
from alembic import command
from tests.isolated_imports import isolated

def exercise(admin, schema):
    assert schema.startswith("fg5h_test_") and schema.isidentifier()
    rev=import_module('migrations.versions.0012_profile')
    with admin.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql(f"SET LOCAL search_path TO {schema}")
        assert db.exec_driver_sql("select current_schema()").scalar_one()==schema
        with Operations.context(MigrationContext.configure(db)):
            rev.downgrade()
            rev.upgrade()
            rev.downgrade()
            rev.upgrade()
        print('PASS rehearsal',flush=True)

def apply(admin):
    with admin.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        db.exec_driver_sql("SET LOCAL lock_timeout='8s'")
        sql="select version_num from migration_meta.alembic_version"
        assert db.exec_driver_sql(sql).scalar_one()=="0011_apple"
        db.exec_driver_sql("LOCK TABLE users IN ACCESS EXCLUSIVE MODE")
        total=db.exec_driver_sql("select count(*) from users").scalar_one()
        conf=Config("alembic.ini")
        conf.attributes["connection"]=db
        command.upgrade(conf,"0012_profile")
        assert db.exec_driver_sql(sql).scalar_one()=="0012_profile"
        db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        assert db.exec_driver_sql("select count(*) from users").scalar_one()==total
        assert db.exec_driver_sql("select count(*) from users where avatar is not null or contact_city is not null").scalar_one()==0
        for col in ('phone','email','password_hash','contact_address','contact_city','avatar','is_active','national_registry_id','id'):
            assert db.exec_driver_sql(f"select has_column_privilege(current_user,'users','{col}','UPDATE')").scalar_one()==(col not in ('is_active','national_registry_id','id'))
    print('PASS committed 0012_profile. User count and protected columns verified',flush=True)

def suite(admin):
    args=[sys.executable,'-B','-X','utf8','-m','pytest','-q','--tb=short','-p','no:cacheprovider']
    with isolated(admin) as env:
        exercise(admin,env["FG_TEST_SCHEMA"])
        for tests in [['--ignore=tests/test_import_race.py'],['tests/test_import_race.py']]:
            subprocess.run(args+tests,env=env,check=True,timeout=480)
    print("Regression schema removed",flush=True)
    with isolated(admin) as env:
        with subprocess.Popen([sys.executable,'-B','-u','-m','tests.check8'],env=env) as server:
            try:
                import urllib.request
                for _ in range(60):
                    if server.poll() is not None:raise RuntimeError('Server failed')
                    try:
                        with urllib.request.urlopen('http://127.0.0.1:8054/demo8/status',timeout=1) as reply:
                            if reply.status==200:break
                    except OSError:time.sleep(1)
                else:raise RuntimeError('Server timeout')
                front=Path.cwd().parent/'frontend'
                for job in [['analyze','--no-pub'],['test','--no-pub','-r','expanded'],
                        ['test','--no-pub','-r','expanded','-d','emulator-5554','--dart-define=FRESH_GUARD_API=http://10.0.2.2:8054','integration_test/profile8_test.dart']]:
                    subprocess.run([shutil.which('flutter.bat'),*job],cwd=front,timeout=900,check=True)
            finally:
                server.terminate()
                server.wait(timeout=12)
    print('Emulator schema removed',flush=True)
    apply(admin)

if __name__=='__main__':
    if not __debug__:raise RuntimeError('Assertions required')
    import tkinter as tk
    from tkinter.simpledialog import askstring
    root=tk.Tk()
    root.withdraw()
    root.attributes("-topmost",True)
    pw=askstring("Fresh Guard 8","PostgreSQL (postgres) - local only\nRun isolated tests and migrate only after success",show="*",parent=root)
    root.destroy()
    if not pw:raise SystemExit("Cancelled")
    admin=create_engine(URL.create("postgresql+psycopg",username="postgres",host="127.0.0.1",port=5432,database="freshguard_db",password=pw),hide_parameters=True)
    del pw
    try:suite(admin)
    finally:admin.dispose()
