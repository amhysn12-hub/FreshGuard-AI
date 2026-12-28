from datetime import timezone
from uuid import UUID

from sqlalchemy import or_, select, text, update
from sqlalchemy.orm import Session

from app.models.import_request import ImportRequest as R
from app.models.offer import Offer
from app.schemas.import_request import RequestView, RequestDetail, RequestPage
from app.services import auth, offers, shipments
from app.services.auth import AuthError
from app.services.notifications import emit


def locked_offer(db: Session, offer_id: UUID):
    # All writers serialize on this offer before checking the offer and request again.
    # Transaction-level locks release on both commit and rollback.
    key = int.from_bytes(offer_id.bytes[:8], "big", signed=True)
    db.execute(text("SELECT pg_advisory_xact_lock(:key)"), {"key": key})
    offer = db.get(Offer, offer_id, populate_existing=True)
    if offer is None:
        raise AuthError("offer_missing", 404)
    return offer


def require_open(db, offer, now):
    if not offer.published_at <= now < offer.expires_at:
        raise AuthError("offer_expired", 409)
    if db.scalar(select(R.id).where(R.offer_id == offer.id, R.status == "accepted")):
        raise AuthError("offer_reserved", 409)


def view(row, offer, viewer, now):
    expired = row.status == "pending" and now >= offer.expires_at
    pending = not expired and row.status == "pending"
    closed = offer.expires_at if expired else row.closed_at
    return RequestView(
        id=row.id, code=f"FG-RQ-{row.number}", offer_id=offer.id, offer_code=f"FG-OF-{offer.number}",
        seller_id=offer.seller_id, buyer_id=row.buyer_id, buyer_name=row.buyer_name,
        buyer_company=row.buyer_company, buyer_phone=row.buyer_phone, buyer_country=row.buyer_country,
        created_at=row.created_at.astimezone(timezone.utc), expires_at=offer.expires_at.astimezone(timezone.utc),
        status="expired" if expired else row.status, closed_at=closed.astimezone(timezone.utc) if closed else None,
        close_reason="offer_expired" if expired else row.close_reason,
        can_cancel=pending and viewer == row.buyer_id, can_decide=pending and viewer == offer.seller_id)


def submit(db, viewer, offer_id):
    offer = locked_offer(db, offer_id)
    if viewer == offer.seller_id:
        raise AuthError("own_offer", 403)
    buyer = auth.profile(db, viewer)
    if buyer.registration_country != offer.destination:
        raise AuthError("wrong_destination", 403)
    now = offers.offer_time()
    require_open(db, offer, now)
    if db.scalar(select(R.id).where(R.offer_id == offer.id, R.buyer_id == viewer,
                                    R.status != "cancelled")):
        raise AuthError("request_duplicate", 409)
    row = R(offer_id=offer.id, buyer_id=viewer, buyer_country=buyer.registration_country,
            buyer_phone=buyer.phone, buyer_company=buyer.company_name, created_at=now,
            buyer_name=" ".join((buyer.first_name, buyer.father_name, buyer.grandfather_name,
                                 buyer.family_name)))
    db.add(row)
    db.flush()
    emit(db, row.id, offer.seller_id, viewer, "request_received", now)
    result = view(row, offer, viewer, now)
    db.commit()
    return result


def change(db, viewer, request_id, action):
    owner = R.buyer_id if action == "cancel" else Offer.seller_id
    offer_id = db.scalar(select(R.offer_id).join(Offer).where(R.id == request_id, owner == viewer))
    if not offer_id:
        raise AuthError("request_missing", 404)
    offer = locked_offer(db, offer_id)
    row = db.get(R, request_id, populate_existing=True)
    now = offers.offer_time()
    if row.status != "pending" or row.created_at > now:
        raise AuthError("request_closed", 409)
    require_open(db, offer, now)
    row.status, row.close_reason = {
        "accept": ("accepted", "seller_accepted"),
        "reject": ("rejected", "seller_rejected"),
        "cancel": ("cancelled", "buyer_cancelled"),
    }[action]
    row.closed_at = now
    db.flush()
    recipient = offer.seller_id if action == "cancel" else row.buyer_id
    emit(db, row.id, recipient, viewer, "request_" + row.status, now)
    if action == "accept":
        shipments.create(db, row, now)
        rejected = db.execute(update(R).where(R.offer_id == offer_id, R.status == "pending")
                   .values(status="rejected", close_reason="another_accepted", closed_at=now)
                   .returning(R.id, R.buyer_id))
        for other_id, buyer_id in rejected:
            emit(db, other_id, buyer_id, None, "request_auto_rejected", now)
    result = view(row, offer, viewer, now)
    db.commit()
    return result


def listing(db, viewer, received, limit, before, offer_id=None):
    stmt = select(R, Offer).join(Offer).where((Offer.seller_id if received else R.buyer_id) == viewer)
    if offer_id is not None:
        if not db.scalar(select(Offer.id).where(Offer.id == offer_id, Offer.seller_id == viewer)):
            raise AuthError("offer_missing", 404)
        stmt = stmt.where(R.offer_id == offer_id)
    if before is not None:
        stmt = stmt.where(R.number < before)
    rows = db.execute(stmt.order_by(R.number.desc()).limit(limit+1)).all()
    now = offers.offer_time()
    return RequestPage(items=[view(r, o, viewer, now) for r, o in rows[:limit]],
                       next_before=rows[limit-1][0].number if len(rows) > limit else None)


def detail(db, viewer, request_id):
    pair = db.execute(select(R, Offer).join(Offer).where(R.id == request_id,
                      or_(R.buyer_id == viewer, Offer.seller_id == viewer))).one_or_none()
    if not pair:
        raise AuthError("request_missing", 404)
    row, offer = pair
    now = offers.offer_time()
    data = db.execute(offers.query(viewer).where(Offer.id == offer.id)).one()
    return RequestDetail(**view(row, offer, viewer, now).model_dump(),
                         offer=offers.view(data, viewer, now))
