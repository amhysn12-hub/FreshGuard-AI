from uuid import UUID

from fastapi import APIRouter, Depends

from app.api.auth import AuthRoute, DB, language
from app.api.offers import Cursor, Limit, Viewer
from app.schemas.auth import Error
from app.schemas.shipment import Command, Event, Page, ShipmentView, Summary
from app.services import shipments as service

router = APIRouter(prefix="/shipments", tags=["Shipments"], route_class=AuthRoute,
                   dependencies=[Depends(language)],
                   responses={code: {"model": Error} for code in (401, 404, 409, 422, 503)})


@router.get("/exports")
def exports(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> Page:
    return service.listing(db, viewer, False, limit, before)


@router.get("/imports")
def imports(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> Page:
    return service.listing(db, viewer, True, limit, before)


@router.get("/summary")
def summary(db: DB, viewer: Viewer) -> Summary:
    return service.summary(db, viewer)


@router.get("/{shipment_id}")
def detail(shipment_id: UUID, db: DB, viewer: Viewer) -> ShipmentView:
    return service.detail(db, viewer, shipment_id)


@router.get("/{shipment_id}/events")
def events(shipment_id: UUID, db: DB, viewer: Viewer) -> list[Event]:
    return service.events(db, viewer, shipment_id)


@router.post("/{shipment_id}/dispatch")
def dispatch(shipment_id: UUID, db: DB, viewer: Viewer, form: Command | None = None) -> ShipmentView:
    """Seller only. Dispatch early before midnight in Asia/Amman on the scheduled day."""
    return service.change(db, viewer, shipment_id, "dispatch")


@router.post("/{shipment_id}/cancel")
def cancel(shipment_id: UUID, db: DB, viewer: Viewer, form: Command | None = None) -> ShipmentView:
    """Seller only. Cancelling a pending shipment keeps its offer closed permanently."""
    return service.change(db, viewer, shipment_id, "cancel")


@router.post("/{shipment_id}/deliver")
def deliver(shipment_id: UUID, db: DB, viewer: Viewer, form: Command | None = None) -> ShipmentView:
    """Buyer only. Confirm receipt once the shipment is in transit."""
    return service.change(db, viewer, shipment_id, "deliver")
