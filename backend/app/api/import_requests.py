from uuid import UUID

from fastapi import APIRouter, Depends

from app.api.auth import AuthRoute, DB, language
from app.api.offers import Cursor, Limit, Viewer
from app.schemas.auth import Error
from app.schemas.import_request import Decision, RequestDetail, RequestPage, RequestView, SubmitRequest
from app.services import import_requests as service

router = APIRouter(tags=["Import requests"], route_class=AuthRoute, dependencies=[Depends(language)],
                   responses={code: {"model": Error} for code in (401, 403, 404, 409, 422, 503)})


@router.post("/offers/{offer_id}/requests", status_code=201)
def submit(offer_id: UUID, form: SubmitRequest, db: DB, viewer: Viewer) -> RequestView:
    """Request the whole offer. Only a cancelled request permits a new submission."""
    return service.submit(db, viewer, offer_id)


@router.get("/offers/{offer_id}/requests")
def for_offer(offer_id: UUID, db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> RequestPage:
    return service.listing(db, viewer, True, limit, before, offer_id)


@router.get("/import-requests/mine")
def mine(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> RequestPage:
    return service.listing(db, viewer, False, limit, before)


@router.get("/import-requests/received")
def received(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> RequestPage:
    return service.listing(db, viewer, True, limit, before)


@router.get("/import-requests/{request_id}")
def detail(request_id: UUID, db: DB, viewer: Viewer) -> RequestDetail:
    return service.detail(db, viewer, request_id)


@router.post("/import-requests/{request_id}/cancel")
def cancel(request_id: UUID, db: DB, viewer: Viewer, form: Decision | None = None) -> RequestView:
    return service.change(db, viewer, request_id, "cancel")


@router.post("/import-requests/{request_id}/accept")
def accept(request_id: UUID, db: DB, viewer: Viewer, form: Decision | None = None) -> RequestView:
    return service.change(db, viewer, request_id, "accept")


@router.post("/import-requests/{request_id}/reject")
def reject(request_id: UUID, db: DB, viewer: Viewer, form: Decision | None = None) -> RequestView:
    return service.change(db, viewer, request_id, "reject")
