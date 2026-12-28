"""Local integration harness only. API routes added only to this process."""
import sys, os, subprocess, tempfile, threading, time
from pathlib import Path
from sqlalchemy import URL, create_engine, text
from tests.isolated_imports import isolated

def serve():
    import uvicorn
    from app.main import app
    from app.database.connection import engine
    from app.services import monitoring as m, offers
    from app import monitor_worker as worker
    from tests.test_import_requests import traders, publish, NOW
    from tests.test_auth import LocalAPI
    from tests.test_shipments import book
    from fastapi.responses import PlainTextResponse
    schema=os.environ["FG_TEST_SCHEMA"]
    assert schema.startswith("fg5h_test_")
    with engine.connect() as db:
        assert db.scalar(text('select current_schema()'))==schema
    m.MEDIA=Path(os.environ["TEST_7K_MEDIA"])
    offers.offer_time=lambda:NOW
    api=LocalAPI(None)
    seller,buyer,_,_=traders(api)
    for _ in range(2):
        path=book(api,publish(api,seller,product="apple"),seller,buyer)
        assert api.post(path+"/dispatch",headers=seller).status_code==200
    stopper=threading.Event()
    worker_thread=threading.Thread(target=worker.consume,kwargs=dict(stop=stopper,paced=True))
    server=uvicorn.Server(uvicorn.Config(app,host="127.0.0.1",port=8054,access_log=False))
    gates=set()
    @app.get('/demo7k/gate/{scene}',response_class=PlainTextResponse)
    def gate(scene:str):
        return "go" if scene in gates else "wait"
    @app.post('/demo7k/go/{scene}')
    def go(scene:str):
        if scene=="finish":server.should_exit=True
        elif scene in ("mixed","healthy"):gates.add(scene)
        return True
    @app.get('/demo7k/check')
    def check():
        with engine.connect() as db:
            return [dict(r) for r in db.execute(text("""
            select s.scenario,s.status,count(r.id) as frames, max(r.elapsed_seconds) as last,
              extract(epoch from max(r.created_at)-min(r.created_at)) as duration
            from monitoring_sessions s left join monitoring_readings r on r.session_id=s.id
            group by s.scenario,s.status""")).mappings()]
    timer=threading.Timer(2400,lambda:setattr(server,"should_exit",True))
    timer.start()
    worker_thread.start()
    try:server.run()
    finally:
        timer.cancel()
        stopper.set()
        worker_thread.join()
        print("Final sessions",check(),flush=True)

def launch():
    import tkinter as tk
    from tkinter.simpledialog import askstring
    root=tk.Tk()
    root.withdraw()
    root.attributes("-topmost",True)
    pw=askstring("Fresh Guard 7K","Local PostgreSQL (postgres)\nIsolated demo only - no migration",show="*",parent=root)
    root.destroy()
    if not pw:raise SystemExit("Cancelled")
    admin=create_engine(URL.create("postgresql+psycopg",username="postgres",host="127.0.0.1",port=5432,database="freshguard_db",password=pw),hide_parameters=True)
    del pw
    try:
        with isolated(admin) as env, tempfile.TemporaryDirectory(dir=Path(__file__).resolve().parent,prefix="media_7k_") as d:
            env["TEST_7K_MEDIA"]=d
            subprocess.run([sys.executable,"-B","-u","-m","tests.demo_7k","serve"],env=env,check=True)
        print("Demo schema and media removed",flush=True)
    finally:admin.dispose()

if __name__=="__main__":
    if len(sys.argv)==1:launch()
    else:serve()
