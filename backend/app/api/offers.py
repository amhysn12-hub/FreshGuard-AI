from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Depends, Query, Response

from app.api.auth import AuthRoute, Bearer, DB, language
from app.schemas.auth import Error
from app.schemas.offer import OfferPage, OfferView, Publish
from app.services import auth, offers

router = APIRouter(prefix="/offers", tags=["Export offers"], route_class=AuthRoute,
                   dependencies=[Depends(language)],
                   responses={code: {"model": Error} for code in (401, 422, 503)})


def seller(db: DB, bearer: Bearer) -> UUID:
    return auth.authenticated(db, bearer.credentials if bearer else "").user_id


Viewer = Annotated[UUID, Depends(seller)]
Limit = Annotated[int, Query(ge=1, le=100)]
Cursor = Annotated[int | None, Query(ge=1, le=9223372036854775807)]


@router.post("", status_code=201, responses={200: {"model": OfferView}, 409: {"model": Error}})
def publish(data: Publish, response: Response, db: DB, viewer: Viewer) -> OfferView:
    """Use English region keys and decimal strings. Shipping starts after the expiry day in Amman.
    The original publication key returns the same offer on retry, even after expiry.
    """
    result, created = offers.publish(db, viewer, data)
    if not created:
        response.status_code = 200
    return result


@router.get("")
def active(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> OfferPage:
    """Active marketplace offers, newest numbers first. Pass next_before as before."""
    return offers.listing(db, viewer, False, limit, before)


@router.get("/mine")
def mine(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> OfferPage:
    """The signed-in seller's active, reserved and expired publications."""
    return offers.listing(db, viewer, True, limit, before)


@router.get("/{offer_id}", responses={404: {"model": Error}})
def detail(offer_id: UUID, db: DB, viewer: Viewer) -> OfferView:
    """Only the seller can view a reserved or expired publication."""
    return offers.detail(db, viewer, offer_id)
