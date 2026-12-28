from uuid import UUID

from fastapi import APIRouter, Depends

from app.api.auth import AuthRoute, DB, language
from app.api.offers import Cursor, Limit, Viewer
from app.schemas.auth import Error
from app.schemas.notification import Inbox, Notice, ReadDisplayed, ReadResult, Summary
from app.services import notifications as service

router = APIRouter(prefix="/notifications", tags=["Notifications"], route_class=AuthRoute,
                   dependencies=[Depends(language)],
                   responses={code: {"model": Error} for code in (401, 404, 409, 422, 503)})


@router.get("/summary")
def summary(db: DB, viewer: Viewer) -> Summary:
    """Poll in the foreground. Reading does not resolve pending decisions."""
    return service.summary(db, viewer)


@router.get("")
def inbox(db: DB, viewer: Viewer, limit: Limit = 20, before: Cursor = None) -> Inbox:
    return service.listing(db, viewer, limit, before)


@router.patch("/read-all")
def read_displayed(form: ReadDisplayed, db: DB, viewer: Viewer) -> ReadResult:
    """Mark only displayed IDs, leaving newly arrived notifications unread."""
    return service.read(db, viewer, form.ids)


@router.get("/{notice_id}")
def detail(notice_id: UUID, db: DB, viewer: Viewer) -> Notice:
    """Only can_decide permits opening the import request for a decision."""
    return service.detail(db, viewer, notice_id)


@router.patch("/{notice_id}/read")
def read_one(notice_id: UUID, db: DB, viewer: Viewer) -> ReadResult:
    return service.read(db, viewer, [notice_id], single=True)


@router.delete("/{notice_id}", status_code=204)
def remove(notice_id: UUID, db: DB, viewer: Viewer):
    """Hide a notification unless it still requires a decision."""
    service.remove(db, viewer, notice_id)
