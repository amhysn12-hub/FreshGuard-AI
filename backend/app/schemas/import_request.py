from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import StrictBool, field_validator

from app.schemas.auth import Input
from app.schemas.offer import OfferView


class SubmitRequest(Input):
    confirmed: StrictBool

    @field_validator("confirmed")
    @classmethod
    def confirmation(cls, value):
        if not value:
            raise ValueError("Confirmation required")
        return value


class Decision(Input):
    """The URL specifies the action. No client-supplied overrides."""


class RequestView(Input):
    id: UUID
    code: str
    offer_id: UUID
    offer_code: str
    seller_id: UUID
    buyer_id: UUID
    buyer_name: str
    buyer_company: str
    buyer_country: str
    buyer_phone: str
    created_at: datetime
    expires_at: datetime
    closed_at: datetime | None
    status: Literal["pending", "accepted", "rejected", "cancelled", "expired"]
    close_reason: str | None
    can_cancel: bool
    can_decide: bool


class RequestDetail(RequestView):
    offer: OfferView


class RequestPage(Input):
    items: list[RequestView]
    next_before: int | None
