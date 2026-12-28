from sqlalchemy import and_, func, select, update

from app.models.notification import Notification as N
from app.models.import_request import ImportRequest as R
from app.models.offer import Offer
from app.schemas.notification import Inbox, Notice, ReadResult, Summary
from app.services import offers
from app.services.auth import AuthError


def emit(db, request_id, recipient, actor, kind, now):
    db.add(N(request_id=request_id, recipient_id=recipient, actor_id=actor,
             type=kind, created_at=now))


def visible(viewer):
    return and_(N.recipient_id == viewer, N.deleted_at.is_(None))


def query(viewer, *fields):
    return (select(*fields).select_from(N).join(R, R.id == N.request_id)
            .join(Offer, Offer.id == R.offer_id).where(visible(viewer)))


def summary(db, viewer):
    pending = and_(N.type == "request_received", Offer.seller_id == viewer,
                   R.status == "pending", Offer.expires_at > offers.offer_time())
    row = db.execute(query(viewer,
        func.count().filter(N.read_at.is_(None)).label("unread"),
        func.count().filter(pending).label("pending"), func.count().label("total"),
        func.max(N.number).label("latest_number"),
        func.greatest(func.max(N.created_at), func.max(N.read_at),
                      func.max(R.closed_at)).label("last_change"))).mappings().one()
    return Summary(**row)


def view(row, viewer, now):
    n, request, offer = row
    status = request.status
    if status == "pending" and now >= offer.expires_at:
        status = "expired"
    seller = viewer == offer.seller_id
    actionable = seller and n.type == "request_received" and status == "pending"
    return Notice(id=n.id, number=n.number, type=n.type, request_id=request.id,
                  request_code=f"FG-RQ-{request.number}", offer_id=offer.id,
                  offer_code=f"FG-OF-{offer.number}", product=offer.product,
                  company=request.buyer_company if seller else offer.company,
                  quantity_tons=offers.amount(offer.quantity_tons),
                  created_at=n.created_at, read_at=n.read_at, request_status=status,
                  can_decide=actionable, can_delete=not actionable)


def listing(db, viewer, limit, before):
    stmt = query(viewer, N, R, Offer)
    if before is not None:
        stmt = stmt.where(N.number < before)
    rows = db.execute(stmt.order_by(N.number.desc()).limit(limit + 1)).all()
    now = offers.offer_time()
    items = [view(row, viewer, now) for row in rows[:limit]]
    return Inbox(items=items, next_before=items[-1].number if len(rows) > limit else None)


def detail(db, viewer, notice_id):
    row = db.execute(query(viewer, N, R, Offer).where(N.id == notice_id)).one_or_none()
    if not row:
        raise AuthError("notice_missing", 404)
    return view(row, viewer, offers.offer_time())


def read(db, viewer, ids, single=False):
    if single:
        detail(db, viewer, ids[0])
    changed = db.execute(update(N).where(visible(viewer), N.id.in_(ids), N.read_at.is_(None))
                         .values(read_at=func.greatest(N.created_at, offers.offer_time()))
                         .returning(N.id)).all()
    db.commit()
    return ReadResult(updated=len(changed))


def remove(db, viewer, notice_id):
    if not detail(db, viewer, notice_id).can_delete:
        raise AuthError("notice_pending", 409)
    removed = db.scalar(update(N).where(visible(viewer), N.id == notice_id)
                        .values(deleted_at=func.greatest(N.created_at, offers.offer_time()))
                        .returning(N.id))
    if not removed:
        raise AuthError("notice_missing", 404)
    db.commit()
