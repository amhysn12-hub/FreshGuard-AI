"""Bound to loopback in a temporary, non-public PostgreSQL schema."""
import os
import subprocess
import sys
import time
from pathlib import Path
from sqlalchemy import text
from app.database.connection import engine

schema=os.environ["FG_TEST_SCHEMA"]
assert schema.startswith("fg5h_test_")
with engine.connect() as db:
    assert db.scalar(text("SELECT current_schema()"))==schema

def run(*args):
    with open('tests/.6g-demo.log','a',encoding='utf8') as log:
        return subprocess.call([sys.executable,'-B','-X','utf8','-u','-m',*args],stdout=log,
                               stderr=subprocess.STDOUT)

def demo():
    import uvicorn
    from app.main import app
    from app.services import offers
    from tests.test_import_requests import NOW
    offers.offer_time=lambda:NOW
    server=uvicorn.Server(uvicorn.Config(app,host="127.0.0.1",port=8054,access_log=False))
    import threading
    th=threading.Thread(target=server.run,daemon=True)
    th.start()
    for i in range(2400):
        if Path("tests/.6g-finish").exists():
            break
        time.sleep(1)
    server.should_exit=True
    th.join(8)

if __name__=="__main__":
    if run("pytest","-q","--tb=short","-p","no:cacheprovider","tests/test_monitoring.py"):
        sys.exit(1)
    if run("tests.monitor_acceptance") or run("tests.monitor_verify"):
        sys.exit(1)
    demo()

