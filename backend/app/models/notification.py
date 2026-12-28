from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import BigInteger, CheckConstraint, DateTime, ForeignKey, Identity, Index, String, UniqueConstraint, text
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base
from app.models.accounts import User
from app.models.import_request import ImportRequest


from app.models.monitoring import alerts

class Notification(Base):
    __tablename__ = "notifications"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    number: Mapped[int] = mapped_column(BigInteger, Identity(always=True), unique=True)
    recipient_id: Mapped[UUID] = mapped_column(ForeignKey(User.id))
    actor_id: Mapped[UUID | None] = mapped_column(ForeignKey(User.id))
    request_id: Mapped[UUID] = mapped_column(ForeignKey(ImportRequest.id))
    monitoring_alert_id: Mapped[UUID | None] = mapped_column(ForeignKey(alerts.c.id))
    type: Mapped[str] = mapped_column(String(32))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    read_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    __table_args__ = (
        Index("uq_notice_event","request_id","type",unique=True,postgresql_where=text("monitoring_alert_id IS NULL")),
        UniqueConstraint("monitoring_alert_id","recipient_id",name="uq_notice_alert"),
        CheckConstraint("(type LIKE 'monitor_%') = (monitoring_alert_id IS NOT NULL)",name="ck_notice_monitor"),
        CheckConstraint("type IN ('request_received','request_cancelled','request_accepted',"
                        "'request_rejected','request_auto_rejected','shipment_dispatched','shipment_delivered','shipment_cancelled','monitor_hot','monitor_cold','monitor_fault','monitor_worker','monitor_camera','monitor_apple_watch','monitor_apple_review','monitor_apple_priority')", name="ck_notice_type"),
        CheckConstraint("recipient_id <> actor_id", name="ck_notice_actor"),
        CheckConstraint("read_at IS NULL OR read_at >= created_at", name="ck_notice_read"),
        CheckConstraint("deleted_at IS NULL OR deleted_at >= created_at", name="ck_notice_deleted"),
        Index("ix_notice_inbox", "recipient_id", "number",
              postgresql_where=text("deleted_at IS NULL")),
    )
