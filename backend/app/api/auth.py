from typing import Annotated

from fastapi import APIRouter, Depends, Header, Request, Response
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from app.database.connection import engine
from app.schemas.auth import Avatar, ContactChange, Error, Login, Profile, Refresh, Register, Tokens
from app.services import auth

MESSAGES = {
    "wrong_password": ("Incorrect current password.", "كلمة المرور الحالية غير صحيحة."),
    "unchanged": ("Enter a different value.", "أدخل قيمة مختلفة."),
    "shipment_missing": ("Shipment unavailable.", "الشحنة غير متاحة."),
    "shipment_state": ("Shipment status does not allow this action.", "حالة الشحنة لا تسمح بهذا الإجراء."),
    "notice_missing": ("Notification unavailable.", "الإشعار غير متاح."),
    "notice_pending": ("A decision is still required.", "لا يمكن حذف إشعار بانتظار قرارك."),
    "offer_expired": ("Offer expired.", "انتهت صلاحية العرض."),
    "offer_reserved": ("Offer already reserved.", "تم حجز العرض."),
    "own_offer": ("You cannot import your own shipment.", "لا يمكنك استيراد شحنتك الخاصة."),
    "wrong_destination": ("Your business must be registered in the destination country.",
                          "يجب أن تكون منشأتك مسجلة في دولة الوجهة."),
    "request_missing": ("Request unavailable.", "الطلب غير متاح."),
    "request_duplicate": ("You already requested this offer.", "سبق أن قدمت طلبًا لهذا العرض."),
    "request_closed": ("This request is closed.", "تم إغلاق الطلب."),
    "publication_conflict": ("This publication key belongs to a different offer.",
                             "مفتاح النشر مستخدم لعرض مختلف."),
    "offer_missing": ("Offer unavailable.", "العرض غير متاح."),
    "invalid_input": ("Check the indicated fields.", "تحقق من الحقول المحددة."),
    "registry_mismatch": ("Details do not match an eligible registration.",
                          "البيانات لا تطابق سجلاً مؤهلاً للتسجيل."),
    "duplicate": ("An account already uses these details.", "هذه البيانات مرتبطة بحساب موجود."),
    "credentials": ("Invalid email or password.", "البريد الإلكتروني أو كلمة المرور غير صحيحة."),
    "session": ("Sign in again.", "يرجى تسجيل الدخول مجددًا."),
    "unavailable": ("Service temporarily unavailable.", "الخدمة غير متاحة مؤقتًا."),
}


def error(request, exc):
    ar = request.headers.get("accept-language", "ar").lower().startswith("ar")
    headers = {"Cache-Control": "no-store", "Content-Language": "ar" if ar else "en"}
    if exc.status == 401:
        headers["WWW-Authenticate"] = "Bearer"
    return JSONResponse(Error(code=exc.code, message=MESSAGES[exc.code][int(ar)],
                              fields=list(exc.fields)).model_dump(),
                        status_code=exc.status, headers=headers)


class AuthRoute(APIRoute):
    def get_route_handler(self):
        handler = super().get_route_handler()

        async def endpoint(request: Request):
            try:
                if request.url.path == "/auth/avatar":
                    size = request.headers.get("content-length", "")
                    if not size.isascii() or not size.isdecimal() or len(size)>8 or int(size)>1400000:
                        return error(request, auth.AuthError("invalid_input",422))
                result = await handler(request)
                result.headers["Cache-Control"] = "no-store"
                return result
            except RequestValidationError as exc:
                fields = sorted({".".join(map(str, e["loc"][1:])) for e in exc.errors()
                                 if e["type"] != "extra_forbidden"})
                return error(request, auth.AuthError("invalid_input", 422, fields))
            except auth.AuthError as exc:
                return error(request, exc)
            except IntegrityError as exc:
                constraint = getattr(getattr(exc.orig, "diag", None), "constraint_name", None)
                if constraint in ("uq_request_winner", "uq_request_non_cancelled"):
                    code = "offer_reserved" if constraint == "uq_request_winner" else "request_duplicate"
                    return error(request, auth.AuthError(code, 409))
                if getattr(exc.orig, "sqlstate", None) == "23505":
                    return error(request, auth.AuthError("duplicate", 409))
                return error(request, auth.AuthError("unavailable", 503))
            except SQLAlchemyError:
                return error(request, auth.AuthError("unavailable", 503))
        return endpoint


def database():
    with Session(engine) as db:
        yield db


def language(accept_language: str = Header(default="ar", description="ar / en")):
    return accept_language


DB = Annotated[Session, Depends(database)]
Bearer = Annotated[HTTPAuthorizationCredentials | None, Depends(HTTPBearer(auto_error=False))]
router = APIRouter(prefix="/auth", tags=["Authentication"], route_class=AuthRoute,
                   dependencies=[Depends(language)],
                   responses={422: {"model": Error}, 503: {"model": Error}})
unauthorized = {401: {"model": Error}}


@router.post("/register", status_code=201, responses={409: {"model": Error}})
def register(form: Register, db: DB) -> Profile:
    """Register a verified trader. Sign in separately to open a session."""
    return auth.register(db, form)


@router.post("/login", responses=unauthorized)
def login(form: Login, db: DB) -> Tokens:
    """Use the access token in Swagger Authorize. Keep the refresh token for renewal."""
    return auth.login(db, form)


@router.post("/refresh", responses=unauthorized)
def refresh(form: Refresh, db: DB) -> Tokens:
    """Replace both tokens without extending the original seven-day session."""
    session = auth.authenticated(db, form.refresh_token.get_secret_value(), refresh=True)
    return auth.issue(db, session)


@router.get("/me", responses=unauthorized)
def me(db: DB, bearer: Bearer) -> Profile:
    session = auth.authenticated(db, bearer.credentials if bearer else "")
    return auth.profile(db, session.user_id, photo=True)


@router.post("/logout", status_code=204, responses=unauthorized)
def logout(db: DB, bearer: Bearer) -> Response:
    """End the current session on this device."""
    session = auth.authenticated(db, bearer.credentials if bearer else "", lock=True)
    session.revoked_at = auth.now()
    db.commit()
    return Response(status_code=204)


@router.post("/update", responses=unauthorized)
def update_account(form: ContactChange, db: DB, bearer: Bearer) -> Profile:
    from app.services.profile_edit import change
    return change(db,bearer.credentials if bearer else "",form)


@router.post("/avatar", responses=unauthorized)
def update_avatar(form: Avatar, db: DB, bearer: Bearer) -> Profile:
    from app.services.profile_edit import avatar
    return avatar(db,bearer.credentials if bearer else "",form)
