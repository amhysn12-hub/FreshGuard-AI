import asyncio
import logging
from datetime import datetime, time, timedelta, timezone

from sqlalchemy import func, or_, select, text
from sqlalchemy.orm import Session

from app.database.connection import engine
from app.models.import_request import ImportRequest as R
from app.models.offer import Offer
from app.models.shipment import Shipment as S, ShipmentEvent
from app.schemas.shipment import Event, Page, ShipmentView, Summary
from app.services import offers
from app.services.auth import AuthError
from app.services.notifications import emit


def midnight(day):
    return datetime.combine(day, time.min, offers.AMMAN).astimezone(timezone.utc)


def create(db, request, now):
    shipment = S(request_id=request.id, created_at=now, updated_at=now)
    db.add(shipment)
    db.flush()
    db.add(ShipmentEvent(shipment_id=shipment.id, event_type="created",
                         new_status="pending", created_at=now))


def query(*fields):
    return (select(*fields).select_from(S).join(R, S.request_id == R.id)
            .join(Offer, R.offer_id == Offer.id))


def participant(viewer):
    return or_(Offer.seller_id == viewer, R.buyer_id == viewer)


def transition(db, row, state, actor, at):
    shipment, request, offer = row
    previous = shipment.status
    shipment.status = state
    shipment.updated_at = at
    recipient = request.buyer_id
    if state == "in_transit":
        shipment.shipped_at = at
        kind = "dispatched"
    elif state == "delivered":
        shipment.delivered_at = at
        recipient = offer.seller_id
        kind = "delivered"
    else:
        shipment.cancelled_at = at
        kind = "cancelled"
    db.add(ShipmentEvent(shipment_id=shipment.id, actor_id=actor,
                         event_type=kind if actor else "auto_dispatched",
                         previous_status=previous, new_status=state, created_at=at))
    emit(db, request.id, recipient, actor, "shipment_" + kind, at)


def locked(db, shipment_id):
    key = int.from_bytes(shipment_id.bytes[:8], "big", signed=True)
    db.execute(text("SELECT pg_advisory_xact_lock(:key)"), {"key": key})
    return db.execute(query(S, R, Offer).where(S.id == shipment_id)
                      .execution_options(populate_existing=True)).one()


def advance(db, row, now):
    due = midnight(row[2].ship_date)
    if row[0].status == "pending" and now >= due:
        transition(db, row, "in_transit", None, due)
        return True
    return False


def dispatch_due(db, viewer=None):
    now = offers.offer_time()
    stmt = query(S.id).where(S.status == "pending",
                             Offer.ship_date <= now.astimezone(offers.AMMAN).date())
    if viewer is not None:
        stmt = stmt.where(participant(viewer))
    ids = db.scalars(stmt.order_by(S.number)).all()
    for shipment_id in ids:
        advance(db, locked(db, shipment_id), now)
        db.commit()
    return len(ids)


def sweep():
    with Session(engine) as db:
        dispatch_due(db)


async def scheduler(stop):
    # Catch up on startup and retry after outages, even without a signed-in device.
    while not stop.is_set():
        try:
            start = offers.offer_time().astimezone(offers.AMMAN).date()
            await asyncio.to_thread(sweep)
            delay = (midnight(start + timedelta(days=1)) - offers.offer_time()).total_seconds()
            delay = max(0, min(300, delay))
        except Exception:
            logging.getLogger(__name__).error("Shipment dispatch scan failed. Retrying in 10 seconds.")
            delay = 10
        try:
            await asyncio.wait_for(stop.wait(), timeout=delay)
        except asyncio.TimeoutError:
            pass


def view(row, viewer):
    s, r, o = row
    seller = viewer == o.seller_id
    ready = seller and s.status == "pending"
    return ShipmentView(
        id=s.id, number=s.number, code=f"FG-SH-{s.number}", request_id=r.id,
        request_code=f"FG-RQ-{r.number}", offer_id=o.id, offer_code=f"FG-OF-{o.number}",
        direction="export" if seller else "import", status=s.status,
        merchant=r.buyer_name if seller else o.seller_name,
        company=r.buyer_company if seller else o.company,
        product=o.product, origin=o.origin, packing=o.packing,
        quantity_tons=offers.amount(o.quantity_tons), price_per_ton=offers.amount(o.price_per_ton),
        total_price=offers.amount(o.total_price), currency=o.currency,
        departure=o.departure, from_region=o.from_region, destination=o.destination,
        to_region=o.to_region, ship_date=o.ship_date, arrival_date=o.arrival_date,
        scheduled_at=midnight(o.ship_date), created_at=s.created_at, updated_at=s.updated_at,
        shipped_at=s.shipped_at, delivered_at=s.delivered_at, cancelled_at=s.cancelled_at,
        can_dispatch=ready, can_cancel=ready, can_deliver=not seller and s.status == "in_transit")


def listing(db, viewer, importing, limit, before):
    dispatch_due(db, viewer)
    stmt = query(S, R, Offer).where((R.buyer_id if importing else Offer.seller_id) == viewer)
    if before is not None:
        stmt = stmt.where(S.number < before)
    rows = db.execute(stmt.order_by(S.number.desc()).limit(limit + 1)).all()
    items = [view(row, viewer) for row in rows[:limit]]
    return Page(items=items, next_before=items[-1].number if len(rows) > limit else None)


def summary(db, viewer):
    dispatch_due(db, viewer)
    counts = db.execute(query(func.count().filter(Offer.seller_id == viewer),
                              func.count().filter(R.buyer_id == viewer),
                              func.count().filter(S.status != "cancelled"))
                        .where(participant(viewer))).one()
    return Summary(exports=counts[0], imports=counts[1], account_total=counts[2])


def detail(db, viewer, shipment_id):
    dispatch_due(db, viewer)
    row = db.execute(query(S, R, Offer).where(S.id == shipment_id, participant(viewer))).one_or_none()
    if row is None:
        raise AuthError("shipment_missing", 404)
    return view(row, viewer)


def events(db, viewer, shipment_id):
    detail(db, viewer, shipment_id)
    rows = db.scalars(select(ShipmentEvent).where(ShipmentEvent.shipment_id == shipment_id)
                      .order_by(ShipmentEvent.number))
    return [Event.model_validate(event) for event in rows]


def change(db, viewer, shipment_id, action):
    owner = R.buyer_id if action == "deliver" else Offer.seller_id
    if not db.scalar(query(S.id).where(S.id == shipment_id, owner == viewer)):
        raise AuthError("shipment_missing", 404)
    row = locked(db, shipment_id)
    now = offers.offer_time()
    automatic = advance(db, row, now)
    expected, target = {"dispatch": ("pending", "in_transit"),
                        "cancel": ("pending", "cancelled"),
                        "deliver": ("in_transit", "delivered")}[action]
    if row[0].status != expected or now < row[0].updated_at:
        if automatic:
            db.commit()
        raise AuthError("shipment_state", 409)
    if automatic:
        db.flush()
    transition(db, row, target, viewer, now)
    result = view(row, viewer)
    db.commit()
    return result
