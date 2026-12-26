from typing import Literal

from fastapi import APIRouter, status
from fastapi.responses import JSONResponse
from pydantic import BaseModel
from sqlalchemy.exc import SQLAlchemyError

from app.database.connection import check_database

router = APIRouter()


class Health(BaseModel):
    status: Literal["ok"] = "ok"
    database: Literal["connected"] = "connected"


class Unavailable(BaseModel):
    status: Literal["unavailable"] = "unavailable"
    database: Literal["unavailable"] = "unavailable"


@router.get("/health", tags=["Health"], response_model=Health,
            responses={503: {"model": Unavailable}})
def health() -> Health | JSONResponse:
    """Check API and database connectivity without changing data."""
    try:
        ready = check_database()
    except SQLAlchemyError:
        ready = False

    if not ready:
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content=Unavailable().model_dump(),
        )
    return Health()
