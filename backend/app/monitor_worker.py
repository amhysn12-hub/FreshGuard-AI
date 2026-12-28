"""Run with backend Python: python -B -m app.monitor_worker. One consumer per database."""
import base64
import json
import logging
import os
from pathlib import Path
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor
from sqlalchemy import select, text, update
from sqlalchemy.orm import Session
from app.database.connection import engine
from app.models.shipment import Shipment
from app.services.monitoring import S, R, now, persist, notify

ROOT = Path(__file__).resolve().parents[2]
logger = logging.getLogger(__name__)


class Bridge:
    process = None

    def close(self):
        p = self.process
        self.process = None
        if p:
            p.kill()
            p.wait()
            p.stdin.close()
            p.stdout.close()

    def rows(self, number, product='banana'):
        if self.process is None or self.process.poll() is not None:
            python = os.getenv("FG_AI_PYTHON") or str(Path(os.environ["LOCALAPPDATA"]) /
                                                     "Programs/Python/Python312/python.exe")
            env = {k:v for k,v in os.environ.items() if not k.startswith(("DB_","PG","FG_"))}
            self.process = subprocess.Popen([python,"-B","-m","worker.bridge"],cwd=ROOT/"ai",
                env=env,stdin=subprocess.PIPE,stdout=subprocess.PIPE)
        p = self.process
        p.stdin.write((json.dumps(dict(product=product,shipment_number=number))+"\n").encode())
        p.stdin.flush()
        for i in range(25):
            with ThreadPoolExecutor(1) as pool:
                try:
                    packet = pool.submit(p.stdout.readline, 8000000).result(timeout=90)
                except Exception:
                    self.close()
                    raise
            row, data = json.loads(packet)
            if (row["elapsed_seconds"] != i*5 or row["shipment_number"] != number
                    or row["product"] != product or row["simulated_hours"] != i*3):
                raise ValueError("invalid worker output")
            yield row, base64.b64decode(data,validate=True)
            p.stdin.write(b"next\n")
            p.stdin.flush()


def claim():
    with Session(engine) as db, db.begin():
        stmt = (select(S.c.id,Shipment.number,S.c.product).join(Shipment)
                .where(S.c.status.in_(["running","queued"]))
                .order_by((S.c.status=="running").desc(),S.c.created_at)
                .limit(1).with_for_update(of=S,skip_locked=True))
        job = db.execute(stmt).first()
        if not job:
            return None
        sid, number, product = job
        last = db.scalar(select(R.c.elapsed_seconds).where(R.c.session_id==sid)
                         .order_by(R.c.elapsed_seconds.desc()).limit(1))
        from sqlalchemy import func
        db.execute(update(S).where(S.c.id==sid).values(status="running",
            started_at=func.coalesce(S.c.started_at,now()),last_heartbeat_at=now()))
        return sid, number, product, last


def consume(*, paced=True, drain=False, stop=None):
    bridge = Bridge()
    with engine.connect() as lock:
        if not lock.scalar(text("select pg_try_advisory_lock(6006,hashtext(current_schema()))")):
            return
        lock.commit()
        try:
            while stop is None or not stop.is_set():
                # Validate the dedicated advisory-lock connection before each claim.
                lock.execute(text("SELECT 1"))
                lock.commit()
                job = claim()
                if not job:
                    if drain:
                        return
                    time.sleep(1)
                    continue
                sid, number, product, last = job
                clock = None
                try:
                    for row, jpeg in bridge.rows(number, product):
                        if stop is not None and stop.is_set():
                            return
                        t = row["elapsed_seconds"]
                        if last is not None and t <= last:
                            continue
                        if clock is None:
                            clock = time.monotonic()-t
                        if paced:
                            time.sleep(max(0,clock+t-time.monotonic()))
                        with Session(engine) as db, db.begin():
                            persist(db,sid,row,jpeg)
                        last = t
                except Exception:
                    bridge.close()
                    logger.exception("Monitoring job interrupted %s",sid)
                    with Session(engine) as db, db.begin():
                        session = db.execute(update(S).where(S.c.id==sid,S.c.status=="running")
                            .values(status="failed",finished_at=now(),error_code="worker_failed")
                            .returning(S)).mappings().first()
                        if session:
                            notify(db,session,"worker",last or 0)
        finally:
            bridge.close()
            lock.execute(text("select pg_advisory_unlock(6006,hashtext(current_schema()))"))
            lock.commit()


if __name__ == "__main__":
    consume()

