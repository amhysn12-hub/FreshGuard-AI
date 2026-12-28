from datetime import date, datetime
from decimal import Decimal
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

from app.schemas.auth import Input

CountryCode = Annotated[str, Field(pattern="^[A-Z]{2}$")]


class Publish(Input):
    publication_key: UUID = Field(description="One UUID per offer. Retry the same publication with this key.")
    confirmed: bool = Field(strict=True)
    product: Literal["banana", "apple"]
    origin: CountryCode
    packing: Literal["cartons", "crates", "other"]
    quantity_tons: str = Field(pattern=r"^[0-9]+(\.[0-9]{1,3})?$", max_length=16, examples=["12.5"])
    price_per_ton: str = Field(pattern=r"^[0-9]+(\.[0-9]{1,2})?$", max_length=16, examples=["520.25"])
    currency: str = Field(pattern="^[A-Z]{3}$")
    departure: CountryCode
    from_region: str = Field(min_length=1, max_length=100, examples=["Irbid"])
    destination: CountryCode
    to_region: str = Field(min_length=1, max_length=100, examples=["Riyadh"])
    ship_date: date
    arrival_date: date

    @field_validator("confirmed")
    @classmethod
    def confirmation(cls, value):
        if not value:
            raise ValueError("Confirmation required")
        return value

    @field_validator("ship_date", "arrival_date", mode="before")
    @classmethod
    def calendar_day(cls, value):
        if not isinstance(value, str) or len(value) != 10 or date.fromisoformat(value).isoformat() != value:
            raise ValueError("Use YYYY-MM-DD")
        return value

    @field_validator("quantity_tons", "price_per_ton")
    @classmethod
    def limits(cls, value, info):
        low, high = (10, 40) if info.field_name == "quantity_tons" else (Decimal("0.01"), 1000000)
        if not low <= Decimal(value) <= high:
            raise ValueError("Out of range")
        return value


class OfferView(BaseModel):
    id: UUID
    code: str
    seller_id: UUID
    seller_name: str
    company: str
    is_mine: bool
    status: Literal["active", "expired", "reserved"]
    is_reserved: bool
    my_request_id: UUID | None
    my_request_status: Literal["pending", "accepted", "rejected", "cancelled", "expired"] | None
    can_request: bool
    can_cancel: bool
    request_count: int | None
    published_at: datetime
    expires_at: datetime
    product: str
    image_key: str
    origin: str
    packing: str
    quantity_tons: str
    price_per_ton: str
    total_price: str
    currency: str
    departure: str
    from_region: str
    from_region_ar: str
    destination: str
    to_region: str
    to_region_ar: str
    ship_date: date
    arrival_date: date
    transit_days: int


class OfferPage(BaseModel):
    items: list[OfferView]
    next_before: int | None
