from datetime import timedelta, timezone
from decimal import Decimal
from uuid import UUID
from zoneinfo import ZoneInfo

from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session, aliased

from app.models.offer import Offer
from app.models.accounts import Business
from app.models.registry import CommercialRecord
from app.models.import_request import ImportRequest as R
from app.models.reference import Country, Currency, Product, Region
from app.schemas.offer import OfferPage, OfferView, Publish
from app.services import auth
from app.services.auth import now as offer_time
from app.services.auth import AuthError

AMMAN = ZoneInfo("Asia/Amman")
LIFETIME = timedelta(hours=48)


def amount(value: Decimal) -> str:
    return format(value.normalize(), "f")


def reserved():
    return select(R.id).where(R.offer_id == Offer.id, R.status == "accepted").correlate(Offer).exists()


def query(viewer):
    source, target = aliased(Region), aliased(Region)
    country = (select(CommercialRecord.registration_country).select_from(Business)
               .join(CommercialRecord).where(Business.user_id == viewer).scalar_subquery())
    count = (select(func.count()).select_from(R).where(R.offer_id == Offer.id,
             R.status != "cancelled", Offer.seller_id == viewer).correlate(Offer).scalar_subquery())
    latest = (select(R.id).where(R.offer_id == Offer.id, R.buyer_id == viewer)
              .order_by(R.number.desc()).limit(1).correlate(Offer).scalar_subquery())
    personal = aliased(R)
    return (select(Offer, Product.image_key, source.name_ar, target.name_ar,
                   reserved(), country, count, personal.id, personal.status)
            .select_from(Offer).outerjoin(personal, personal.id == latest).join(Product, Product.code == Offer.product)
            .join(source, (source.country_code == Offer.departure) & (source.name_en == Offer.from_region))
            .join(target, (target.country_code == Offer.destination) & (target.name_en == Offer.to_region)))


def view(row, viewer, now):
    offer, image, source, target, booked, country, count, request_id, state = row
    active = offer.published_at <= now < offer.expires_at and not booked
    if state == "pending" and now >= offer.expires_at:
        state = "expired"
    return OfferView(
        id=offer.id, code=f"FG-OF-{offer.number}", seller_id=offer.seller_id,
        seller_name=offer.seller_name, company=offer.company, is_mine=viewer == offer.seller_id,
        status="reserved" if booked else "active" if active else "expired",
        is_reserved=booked, my_request_id=request_id, my_request_status=state,
        can_request=active and viewer != offer.seller_id and country == offer.destination
                    and state in (None, "cancelled"),
        can_cancel=active and state == "pending",
        request_count=count if viewer == offer.seller_id else None,
        published_at=offer.published_at.astimezone(timezone.utc),
        expires_at=offer.expires_at.astimezone(timezone.utc),
        product=offer.product, image_key=image, origin=offer.origin, packing=offer.packing,
        quantity_tons=amount(offer.quantity_tons), price_per_ton=amount(offer.price_per_ton),
        total_price=amount(offer.total_price), currency=offer.currency, departure=offer.departure,
        from_region=offer.from_region, from_region_ar=source, destination=offer.destination,
        to_region=offer.to_region, to_region_ar=target, ship_date=offer.ship_date,
        arrival_date=offer.arrival_date, transit_days=(offer.arrival_date - offer.ship_date).days)


def validate(db, data, now):
    errors = []
    if data.departure == data.destination:
        errors.append("destination")
    for code, region, field in ((data.departure, data.from_region, "from_region"),
                                (data.destination, data.to_region, "to_region")):
        if not db.scalar(select(Region.id).where(Region.country_code == code, Region.name_en == region)):
            errors.append(field)
    if not db.get(Country, data.origin):
        errors.append("origin")
    if not db.get(Currency, data.currency):
        errors.append("currency")
    if not db.scalar(select(Product.id).where(Product.code == data.product, Product.is_active)):
        errors.append("product")
    expiry_day = (now + LIFETIME).astimezone(AMMAN).date()
    latest = now.astimezone(AMMAN).date() + timedelta(days=90)
    if not expiry_day < data.ship_date <= latest:
        errors.append("ship_date")
    if not 0 <= (data.arrival_date - data.ship_date).days <= 30:
        errors.append("arrival_date")
    if errors:
        raise AuthError("invalid_input", 422, errors)


def publish(db: Session, seller: UUID, data: Publish):
    now = offer_time()
    values = data.model_dump(exclude={"confirmed"})
    for field in ("price_per_ton", "quantity_tons"):
        values[field] = Decimal(values[field])
    by_key = query(seller).where(Offer.seller_id == seller, Offer.publication_key == data.publication_key)

    def original(row):
        if any(getattr(row[0], key) != value for key, value in values.items()):
            raise AuthError("publication_conflict", 409, ["publication_key"])
        return view(row, seller, now), False

    previous = db.execute(by_key).one_or_none()
    if previous:
        return original(previous)
    validate(db, data, now)
    profile = auth.profile(db, seller)
    # A unique key per seller makes concurrent retries converge on the same row.
    statement = (insert(Offer).values(**values, seller_id=seller,
                 seller_name=f"{profile.first_name} {profile.family_name}", company=profile.company_name,
                 published_at=now, expires_at=now + LIFETIME)
                 .on_conflict_do_nothing(constraint="uq_offer_publication").returning(Offer.id))
    inserted = db.scalar(statement)
    row = db.execute(by_key).one()
    if inserted is None:
        return original(row)
    result = view(row, seller, now)
    db.commit()
    return result, True


def listing(db: Session, viewer: UUID, mine: bool, limit: int, before: int | None):
    now = offer_time()
    stmt = query(viewer)
    if mine:
        stmt = stmt.where(Offer.seller_id == viewer)
    else:
        stmt = stmt.where(Offer.published_at <= now, Offer.expires_at > now, ~reserved())
    if before is not None:
        stmt = stmt.where(Offer.number < before)
    rows = db.execute(stmt.order_by(Offer.number.desc()).limit(limit + 1)).all()
    return OfferPage(items=[view(r, viewer, now) for r in rows[:limit]],
                     next_before=rows[limit-1][0].number if len(rows) > limit else None)


def detail(db: Session, viewer: UUID, offer_id: UUID):
    now = offer_time()
    row = db.execute(query(viewer).where(Offer.id == offer_id,
                     ((Offer.expires_at > now) & ~reserved()) | (Offer.seller_id == viewer))).one_or_none()
    if row is None:
        raise AuthError("offer_missing", 404)
    return view(row, viewer, now)
