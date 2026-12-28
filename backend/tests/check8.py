"""Isolated regression suite and emulator server. No changes to public here."""
import sys,os,threading,tempfile
from pathlib import Path
from sqlalchemy import text

def serve():
    from app.database.connection import engine
    from app.services import offers,monitoring
    from tests.test_auth import LocalAPI
    from tests.test_import_requests import traders,NOW
    from app.main import app
    import uvicorn
    schema=os.environ['FG_TEST_SCHEMA']
    assert schema.startswith("fg5h_test_")
    with engine.connect() as db:
        assert db.scalar(text('select current_schema()'))==schema
    offers.offer_time=lambda:NOW
    traders(LocalAPI(None))
    server=uvicorn.Server(uvicorn.Config(app,host="127.0.0.1",port=8054,access_log=False))
    @app.get("/demo8/status")
    def status():
        return {"phase":8}
    timer=threading.Timer(1800,lambda:setattr(server,'should_exit',True))
    timer.start()
    try:server.run()
    finally:timer.cancel()

if __name__=="__main__":serve()
