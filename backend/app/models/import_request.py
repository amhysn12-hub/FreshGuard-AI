"""Request history. Expiry is derived from the linked offer at read/decision time."""
from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import UniqueConstraint, BigInteger, CheckConstraint, DateTime, ForeignKey, Identity, Index, String, text
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base
from app.models.accounts import User
from app.models.offer import Offer
from app.models.reference import Country


class ImportRequest(Base):
    __tablename__ = "import_requests"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    number: Mapped[int] = mapped_column(BigInteger, Identity(always=True, start=100001), unique=True)
    offer_id: Mapped[UUID] = mapped_column(ForeignKey(Offer.id))
    buyer_id: Mapped[UUID] = mapped_column(ForeignKey(User.id))
    buyer_name: Mapped[str] = mapped_column(String(483))
    buyer_company: Mapped[str] = mapped_column(String(200))
    buyer_phone: Mapped[str] = mapped_column(String(16))
    buyer_country: Mapped[str] = mapped_column(ForeignKey(Country.code))
    status: Mapped[str] = mapped_column(String(12), server_default="pending")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    closed_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    close_reason: Mapped[str | None] = mapped_column(String(32))

    __table_args__ = (
        UniqueConstraint('id','status',name='uq_request_id_status'),
        CheckConstraint("length(trim(buyer_name)) > 0 AND length(trim(buyer_company)) > 0 "
                        "AND buyer_phone ~ '^[+][1-9][0-9]{6,14}$'", name="ck_request_contact"),
        CheckConstraint(
            "(status='pending' AND closed_at IS NULL AND close_reason IS NULL) OR "
            "(closed_at IS NOT NULL AND closed_at >= created_at AND close_reason IS NOT NULL AND ("
            "(status='cancelled' AND close_reason='buyer_cancelled') OR "
            "(status='accepted' AND close_reason='seller_accepted') OR "
            "(status='rejected' AND close_reason IN ('seller_rejected','another_accepted'))))",
            name="ck_request_state"),
        Index("uq_request_non_cancelled", "offer_id", "buyer_id", unique=True,
              postgresql_where=text("status <> 'cancelled'")),
        Index("uq_request_winner", "offer_id", unique=True,
              postgresql_where=text("status = 'accepted'")),
        Index("ix_request_buyer_number", "buyer_id", "number"),
        Index("ix_request_offer_number", "offer_id", "number"),
    )
