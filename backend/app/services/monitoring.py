from datetime import datetime, timezone
from pathlib import Path
from uuid import uuid4
from sqlalchemy import select, update
from app.models.monitoring import sessions as S, readings as R, decisions as D, alerts as A
from app.models.notification import Notification
from app.services import shipments, apple_monitoring as apple
from app.services.auth import AuthError

MEDIA = Path(__file__).resolve().parents[3] / "monitoring_media"
SCENES = ("preventive","adaptive","emergency")


def now():
    return datetime.now(timezone.utc)


def session_for(db, shipment_id):
    return db.execute(select(S).where(S.c.shipment_id == shipment_id)).mappings().one_or_none()


def start(db, viewer, shipment_id):
    shipments.detail(db, viewer, shipment_id)
    shipment, request, offer = shipments.locked(db, shipment_id)
    existing = session_for(db, shipment_id)
    if existing:
        return dict(existing)
    if shipment.status != "in_transit" or offer.product not in ("banana","apple"):
        raise AuthError("shipment_state", 409)
    values = dict(id=uuid4(), shipment_id=shipment_id, started_by=viewer, created_at=now(),
                  product=offer.product, status="queued",
                  scenario=SCENES[shipment.number % 3], mode="dynamic",
                  model_version="banana-yolo-mobilenet-v2")
    if offer.product == "apple":
        values.update(scenario=("healthy","mixed")[shipment.number%2],mode="replay",
                      model_version="apple-yolo26-v1")
    result = db.execute(S.insert().values(**values).returning(S)).mappings().one()
    db.commit()
    return dict(result)


def path_for(sid, t):
    return MEDIA / str(sid) / f"frame_{t:03}.jpg"


def snapshot(db, viewer, shipment_id):
    shipment = shipments.detail(db,viewer,shipment_id)
    session = session_for(db, shipment_id)
    if not session:
        return dict(status="idle", shipment=shipment, readings=[], alerts=[])
    sid = session["id"]
    cols = [c for c in R.c if c.name != "image_key"]
    rows = [dict(r) for r in db.execute(select(*cols,D.c.new_target,D.c.previous_target,
        D.c.changed,D.c.reason,D.c.cooling_available).select_from(R.outerjoin(D,R.c.id==D.c.reading_id))
        .where(R.c.session_id==sid).order_by(R.c.elapsed_seconds)).mappings()]
    alarms = [dict(a) for a in db.execute(select(A).where(A.c.session_id==sid)
              .order_by(A.c.start_second,A.c.type)).mappings()]
    report = None
    if session["status"] == "completed" and rows and session["product"]=="apple":
        report = apple.report(rows)
    elif session["status"] == "completed" and rows:
        temps = [r["air_temperature"] for r in rows]
        report = dict(min_c=min(temps),max_c=max(temps),mean_c=sum(temps)/len(temps),
                      changes=sum(r["changed"] for r in rows),
                      emergency_minutes=sum((a["end_second"] if a["end_second"] is not None else 120)
                         - a["start_second"] for a in alarms if a["type"] in ("hot","cold"))*36,
                      first=rows[0],last=rows[-1],science=rows[-1]["science"])
    extra = {}
    if session["product"]=="apple":
        extra["labels"] = {k:dict(ar=v[0],en=v[1]) for k,v in apple.TEXT.items()}
    return dict(**session,**extra,shipment=shipment,readings=rows,latest=rows[-1] if rows else None,
                alerts=alarms,report=report)


def notify(db, session, kind, t, rid=None, severity="critical", *, send=True):
    aid = uuid4()
    db.execute(A.insert().values(id=aid,session_id=session["id"],reading_id=rid,
        type=kind,severity=severity,start_second=t,created_at=now()))
    if send and (severity == "critical" or kind.startswith("apple_")):
        s,r,o = db.execute(shipments.query(shipments.S,shipments.R,shipments.Offer)
                           .where(shipments.S.id==session["shipment_id"])).one()
        for user in (r.buyer_id,o.seller_id):
            db.add(Notification(monitoring_alert_id=aid,recipient_id=user,request_id=r.id,
                                type="monitor_"+kind,created_at=now()))


def evaluate(db, session, row, rid, previous):
    t = row["elapsed_seconds"]
    active = {a.type:a.id for a in db.execute(select(A).where(
        A.c.session_id==session["id"],A.c.resolved_at.is_(None)))}
    conditions = {}
    if row["decision"] == "heat_emergency":
        conditions["hot"] = "critical"
    if row["decision"] == "cold_guard":
        conditions["cold"] = "critical"
    if not row["cooling_available"]:
        conditions["fault"] = "critical"
    if not row["regions"]:
        conditions["camera"] = "critical"
    elif row["quality"] in ("uncertain","too_few"):
        conditions["quality"] = "info"
    if row["regions"] and row["counts"]["rotten"] / row["regions"] >= .03:
        conditions["damage"] = "warning"
    if previous is not None and row["filtered_pct"] is not None and row["filtered_pct"]-previous >= 8:
        conditions["rapid"] = "warning"
    dose=row["science"]
    if dose["warm_degree_hours"]>=24:
        conditions["warm_exposure"]="warning"
    if dose["cold_degree_hours"]>=1:
        conditions["cold_exposure"]="warning"
    for kind, aid in active.items():
        if kind not in conditions:
            db.execute(update(A).where(A.c.id==aid).values(end_second=t,resolved_at=now()))
    for kind, severity in conditions.items():
        if kind not in active:
            notify(db, session, kind, t, rid, severity)


def persist(db, sid, row, jpeg):
    session = db.execute(select(S).where(S.c.id==sid).with_for_update()).mappings().one()
    latest = db.execute(select(R.c.elapsed_seconds,D.c.new_target,R.c.filtered_ripeness,R.c.apple_assessment)
        .select_from(R.outerjoin(D,R.c.id==D.c.reading_id)).where(R.c.session_id==sid)
        .order_by(R.c.elapsed_seconds.desc()).limit(1)).first()
    t = row["elapsed_seconds"]
    if (session["status"] != "running" or t != (latest[0]+5 if latest else 0)
            or session["scenario"] != row["scenario"] or row["fixed_masks"] is not False
            or session["product"]!=row["product"] or type(t) is not int or t>120
            or not jpeg.startswith(b"\xff\xd8") or not jpeg.endswith(b"\xff\xd9")):
        raise ValueError("Invalid monitoring sequence")
    dest = path_for(sid,t)
    rid = uuid4()
    common = dict(id=rid,session_id=sid,elapsed_seconds=t,simulated_minutes=t*36,
        detected_count=row["regions"],mean_confidence=row["mean_confidence"],
        processing_ms=row["timings_ms"]["total"],image_key=str(dest.relative_to(MEDIA)),created_at=now())
    if session["product"]=="apple":
        a = apple.persist_apple(db,common,row,latest[3] if latest else None)
        apple_alerts(db,session,rid,t,a)
    else:
        persist_banana(db,session,row,common,latest)
    dest.parent.mkdir(parents=True,exist_ok=True)
    temp = dest.with_suffix(".tmp")
    try:
        temp.write_bytes(jpeg)
        temp.replace(dest)
    finally:
        temp.unlink(missing_ok=True)
    values = dict(last_heartbeat_at=now(),mode=row["mode"])
    if t==120:
        values.update(status="completed",finished_at=now())
    db.execute(update(S).where(S.c.id==sid).values(**values))



def apple_alerts(db,session,rid,t,a):
    kinds = {"watch":"info","review":"warning","priority":"critical"}
    status = a["status"]
    kind = "apple_"+status if status in kinds else "camera" if status=="unknown" else None
    prior = db.execute(select(A.c.id,A.c.type,A.c.resolved_at).where(A.c.session_id==session["id"])).all()
    seen = False
    for old in prior:
        if old.type==kind and old.resolved_at is None:
            seen = True
        elif old.resolved_at is None and (old.type.startswith("apple_") or old.type=="camera"):
            db.execute(update(A).where(A.c.id==old.id).values(end_second=t,resolved_at=now()))
    if kind and not seen:
        # Keep a timeline of recurrences, but send each visual escalation only once.
        repeat = any(old.type==kind for old in prior)
        notify(db,session,kind,t,rid,kinds.get(status,"critical"),send=not repeat)


def persist_banana(db,session,row,common,latest):
    rid = common["id"]
    science=row.get("science")
    if not science or science["version"]!=2 or science["action"]!=row["decision"]:
        raise ValueError("Invalid decision telemetry")
    from math import isfinite
    if any(v is not None and (not isfinite(v) or not 0<=v<=1)
           for key in ("factors","weights","contributions") for v in science[key].values()):
        raise ValueError("Invalid factors")
    if science["score"] is not None and abs(sum(v or 0 for v in science["contributions"].values())-science["score"])>1e-7:
        raise ValueError("Inconsistent score")
    db.execute(R.insert().values(**common,product="banana",**{k+"_count":v for k,v in row["counts"].items()},
        air_temperature=row["air_c"],ripeness_ratio=row["ripeness_pct"],
        filtered_ripeness=row["filtered_pct"],quality_status=row["quality"],science=science))
    db.execute(D.insert().values(id=uuid4(),reading_id=rid,previous_target=latest[1] if latest else 14,
        new_target=row["target_c"],changed=row["changed"],reason=row["decision"],
        cooling_available=row["cooling_available"],created_at=now()))
    evaluate(db,session,row,rid,latest[2] if latest else None)
