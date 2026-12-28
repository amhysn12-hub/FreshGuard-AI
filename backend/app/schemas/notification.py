from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field

from app.schemas.auth import Input


class ReadDisplayed(Input):
    ids: list[UUID] = Field(min_length=1, max_length=100,
                            description="Only notification IDs displayed on the device.")


class ReadResult(BaseModel):
    updated: int


class Summary(BaseModel):
    unread: int
    pending: int
    total: int
    latest_number: int | None
    last_change: datetime | None
    poll_seconds: int = 5


class Notice(BaseModel):
    id: UUID
    number: int
    type: Literal["request_received", "request_cancelled", "request_accepted",
                  "request_rejected", "request_auto_rejected",
                  "shipment_dispatched", "shipment_delivered", "shipment_cancelled","monitor_hot","monitor_cold","monitor_fault","monitor_worker","monitor_camera","monitor_apple_watch","monitor_apple_review","monitor_apple_priority"]
    request_id: UUID
    request_code: str
    offer_id: UUID
    offer_code: str
    company: str
    product: str
    quantity_tons: str
    created_at: datetime
    read_at: datetime | None
    request_status: str
    can_decide: bool
    can_delete: bool


class Inbox(BaseModel):
    items: list[Notice]
    next_before: int | None
