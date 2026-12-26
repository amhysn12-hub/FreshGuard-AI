"""Published offers only. Unfinished forms stay on the device."""
from datetime import date, datetime
from decimal import Decimal
from uuid import UUID, uuid4

from sqlalchemy import (BigInteger, CheckConstraint, Computed, DateTime, ForeignKey,
                        ForeignKeyConstraint, Identity, Index, Numeric, String, UniqueConstraint)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base
from app.models.accounts import User
from app.models.reference import Country, Currency, Product


class Offer(Base):
    __tablename__ = "export_offers"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    number: Mapped[int] = mapped_column(BigInteger, Identity(always=True, start=100001), unique=True)
    seller_id: Mapped[UUID] = mapped_column(ForeignKey(User.id))
    publication_key: Mapped[UUID]
    seller_name: Mapped[str] = mapped_column(String(241))
    company: Mapped[str] = mapped_column(String(200))
    product: Mapped[str] = mapped_column(ForeignKey(Product.code))
    origin: Mapped[str] = mapped_column(ForeignKey(Country.code))
    packing: Mapped[str] = mapped_column(String(10))
    departure: Mapped[str] = mapped_column(String(2))
    from_region: Mapped[str] = mapped_column(String(100))
    destination: Mapped[str] = mapped_column(String(2))
    to_region: Mapped[str] = mapped_column(String(100))
    ship_date: Mapped[date]
    arrival_date: Mapped[date]
    currency: Mapped[str] = mapped_column(ForeignKey(Currency.code))
    # Unconstrained numeric avoids silently rounding invalid inputs before CHECK.
    quantity_tons: Mapped[Decimal] = mapped_column(Numeric)
    price_per_ton: Mapped[Decimal] = mapped_column(Numeric)
    total_price: Mapped[Decimal] = mapped_column(
        Numeric(10, 2), Computed("round(price_per_ton * quantity_tons, 2)", persisted=True))
    published_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    __table_args__ = (
        UniqueConstraint("seller_id", "publication_key", name="uq_offer_publication"),
        ForeignKeyConstraint(["departure", "from_region"], ["regions.country_code", "regions.name_en"]),
        ForeignKeyConstraint(["destination", "to_region"], ["regions.country_code", "regions.name_en"]),
        CheckConstraint("departure <> destination", name="ck_offer_route"),
        CheckConstraint("packing IN ('crates','cartons','other')", name="ck_offer_packing"),
        CheckConstraint("quantity_tons BETWEEN 10 AND 40 AND scale(quantity_tons) <= 3",
                        name="ck_offer_quantity"),
        CheckConstraint("price_per_ton BETWEEN 0.01 AND 1000000 AND scale(price_per_ton) <= 2",
                        name="ck_offer_price"),
        CheckConstraint("expires_at = published_at + interval '48 hours'", name="ck_offer_expiry"),
        CheckConstraint("ship_date > (expires_at AT TIME ZONE 'Asia/Amman')::date AND "
                        "ship_date <= (published_at AT TIME ZONE 'Asia/Amman')::date + 90",
                        name="ck_offer_shipping"),
        CheckConstraint("arrival_date - ship_date BETWEEN 0 AND 30", name="ck_offer_arrival"),
        Index("ix_offer_seller_number", "seller_id", "number"),
        Index("ix_offer_expiry", "expires_at"),
    )
