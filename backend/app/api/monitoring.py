from uuid import UUID
from fastapi import APIRouter, Depends, Response
from sqlalchemy import select
from app.api.auth import AuthRoute, DB, language
from app.api.offers import Viewer
from app.schemas.shipment import Command
from app.services import monitoring as m, shipments
from app.services.auth import AuthError

router = APIRouter(prefix="/shipments/{shipment_id}/monitoring",tags=["Monitoring"],
                   route_class=AuthRoute,dependencies=[Depends(language)])


@router.post("/start")
def start(shipment_id: UUID, db: DB, viewer: Viewer, form: Command | None = None):
    return m.start(db, viewer, shipment_id)


@router.get("")
def status(shipment_id: UUID, db: DB, viewer: Viewer):
    return m.snapshot(db, viewer, shipment_id)


@router.get("/readings")
def readings(shipment_id: UUID, db: DB, viewer: Viewer):
    return {"items": status(shipment_id, db, viewer)["readings"]}


@router.get("/alerts")
def alerts(shipment_id: UUID, db: DB, viewer: Viewer):
    return {"items": status(shipment_id, db, viewer)["alerts"]}


@router.get("/decisions")
def decisions(shipment_id: UUID, db: DB, viewer: Viewer):
    keys = ("elapsed_seconds","previous_target","new_target","changed","reason","cooling_available","science")
    result = status(shipment_id, db, viewer)
    if result.get("product")=="apple":
        keys = ("elapsed_seconds","apple_assessment","disease_counts","uncertain_count")
    return {"items":[{k:r[k] for k in keys} for r in result["readings"]]}


@router.get("/report")
def report(shipment_id: UUID, db: DB, viewer: Viewer):
    result = status(shipment_id, db, viewer)
    if not result.get("report"):
        raise AuthError("shipment_state",409)
    return result


@router.get("/frames/{second}",responses={200:{"content":{"image/jpeg":{}}}},response_class=Response)
def frame(shipment_id: UUID, second: int, db: DB, viewer: Viewer):
    shipments.detail(db,viewer,shipment_id)
    if 0 <= second <= 120 and second%5==0:
        sid = db.scalar(select(m.S.c.id).join(m.R,m.S.c.id==m.R.c.session_id).where(m.S.c.shipment_id==shipment_id,
                         m.R.c.elapsed_seconds==second))
        if sid:
            try:
                return Response(m.path_for(sid,second).read_bytes(),media_type="image/jpeg")
            except FileNotFoundError:
                pass
    raise AuthError("shipment_missing",404)

