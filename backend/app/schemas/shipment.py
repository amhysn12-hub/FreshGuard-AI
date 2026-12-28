from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict

from app.schemas.auth import Input


class Command(Input):
    """Server determines actor, status and time."""


class ShipmentView(BaseModel):
    id: UUID
    code: str
    number: int
    request_id: UUID
    request_code: str
    offer_id: UUID
    offer_code: str
    direction: Literal["export", "import"]
    merchant: str
    company: str
    status: Literal["pending", "in_transit", "delivered", "cancelled"]
    product: str
    origin: str
    packing: str
    quantity_tons: str
    price_per_ton: str
    total_price: str
    currency: str
    departure: str
    from_region: str
    destination: str
    to_region: str
    ship_date: date
    arrival_date: date
    scheduled_at: datetime
    created_at: datetime
    updated_at: datetime
    shipped_at: datetime | None
    delivered_at: datetime | None
    cancelled_at: datetime | None
    can_dispatch: bool
    can_cancel: bool
    can_deliver: bool


class Page(BaseModel):
    items: list[ShipmentView]
    next_before: int | None


class Summary(BaseModel):
    exports: int
    imports: int
    account_total: int


class Event(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: UUID
    actor_id: UUID | None
    event_type: str
    previous_status: str | None
    new_status: str
    created_at: datetime
