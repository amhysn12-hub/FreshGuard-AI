from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import (BigInteger, CheckConstraint, DateTime, ForeignKey, ForeignKeyConstraint,
                        Identity, Index, String, UniqueConstraint, text)
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base
from app.models.accounts import User
from app.models.import_request import ImportRequest


class Shipment(Base):
    __tablename__ = "shipments"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    number: Mapped[int] = mapped_column(BigInteger, Identity(always=True, start=100001), unique=True)
    request_id: Mapped[UUID] = mapped_column(unique=True)
    request_status: Mapped[str] = mapped_column(String(12), server_default="accepted")
    status: Mapped[str] = mapped_column(String(12), server_default="pending")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    shipped_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    delivered_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    cancelled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

    __table_args__ = (
        ForeignKeyConstraint(["request_id", "request_status"], [ImportRequest.id, ImportRequest.status]),
        CheckConstraint("request_status='accepted'", name="ck_shipment_accepted"),
        CheckConstraint("""
            updated_at >= created_at AND (
            (status='pending' AND updated_at=created_at AND shipped_at IS NULL AND
                delivered_at IS NULL AND cancelled_at IS NULL) OR
            (status='cancelled' AND cancelled_at IS NOT NULL AND updated_at=cancelled_at
                AND shipped_at IS NULL AND delivered_at IS NULL) OR
            (status='in_transit' AND shipped_at IS NOT NULL AND updated_at=shipped_at
                AND delivered_at IS NULL AND cancelled_at IS NULL) OR
            (status='delivered' AND shipped_at IS NOT NULL AND shipped_at>=created_at
                AND delivered_at IS NOT NULL AND delivered_at>=shipped_at
                AND updated_at=delivered_at AND cancelled_at IS NULL))
        """, name="ck_shipment_state"),
        Index("ix_shipment_pending", "request_id", postgresql_where=text("status='pending'")),
    )


class ShipmentEvent(Base):
    __tablename__ = "shipment_events"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    number: Mapped[int] = mapped_column(BigInteger, Identity(always=True), unique=True)
    shipment_id: Mapped[UUID] = mapped_column(ForeignKey(Shipment.id))
    actor_id: Mapped[UUID | None] = mapped_column(ForeignKey(User.id))
    event_type: Mapped[str] = mapped_column(String(24))
    previous_status: Mapped[str | None] = mapped_column(String(12))
    new_status: Mapped[str] = mapped_column(String(12))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    __table_args__ = (
        UniqueConstraint("shipment_id", "new_status", name="uq_shipment_event_state"),
        CheckConstraint("""
            (event_type='created' AND actor_id IS NULL AND previous_status IS NULL AND new_status='pending')
            OR (previous_status IS NOT NULL AND (
              (previous_status='pending' AND new_status='in_transit' AND
                ((event_type='auto_dispatched' AND actor_id IS NULL)
                 OR (event_type='dispatched' AND actor_id IS NOT NULL)))
              OR (previous_status='pending' AND new_status='cancelled' AND event_type='cancelled' AND actor_id IS NOT NULL)
              OR (previous_status='in_transit' AND new_status='delivered' AND event_type='delivered' AND actor_id IS NOT NULL)))
        """, name="ck_shipment_event"),
    )
