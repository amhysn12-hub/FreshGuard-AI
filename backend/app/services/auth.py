from base64 import b64encode
from datetime import datetime, timedelta, timezone
from hashlib import sha256
import secrets

from sqlalchemy import select
from sqlalchemy.orm import Session, undefer

from app.models.accounts import (Business, User, create_account, hash_password,
                                 normalize_email, verify_password)
from app.models.auth import AuthSession
from app.models.registry import CommercialRecord, NationalRecord
from app.schemas.auth import Login, Profile, Register, Tokens

ACCESS = timedelta(minutes=15)
LIFETIME = timedelta(days=7)
_DUMMY = hash_password("Aa1!" + secrets.token_hex(12))


class AuthError(Exception):
    def __init__(self, code, status, fields=()):
        self.code, self.status, self.fields = code, status, fields


def now():
    return datetime.now(timezone.utc)


def digest(value: str):
    return sha256(value.encode()).hexdigest()


def register(db: Session, form: Register):
    try:
        user, _ = create_account(db, email=form.email, phone=form.phone,
                                 phone_country=form.phone_country,
                                 password=form.password.get_secret_value(),
                                 registry=form.registry.model_dump())
    except ValueError as exc:
        field = {"Invalid email": "email", "Invalid password": "password",
                 "Invalid phone": "phone", "Unsupported phone country": "phone_country"}.get(str(exc))
        if field:
            raise AuthError("invalid_input", 422, [field]) from None
        raise AuthError("registry_mismatch", 422, ["registry"]) from None
    result = profile(db, user.id)
    db.commit()
    return result


def issue(db: Session, session: AuthSession):
    access, refresh = secrets.token_urlsafe(32), secrets.token_urlsafe(32)
    session.access_digest = digest(access)
    session.refresh_digest = digest(refresh)
    session.access_until = min(now() + ACCESS, session.expires_at).astimezone(timezone.utc)
    result = Tokens(access_token=access, refresh_token=refresh,
                    access_expires_at=session.access_until, session_expires_at=session.expires_at.astimezone(timezone.utc))
    db.add(session)
    db.commit()
    return result


def login(db: Session, form: Login):
    try:
        address = normalize_email(form.email)
    except ValueError:
        address = ""
    user = db.scalar(select(User).options(undefer(User.password_hash)).where(User.email == address).with_for_update(of=User))
    valid = verify_password(user.password_hash if user else _DUMMY, form.password.get_secret_value())
    if not valid or user is None or not user.is_active:
        raise AuthError("credentials", 401)
    return issue(db, AuthSession(user_id=user.id, expires_at=now() + LIFETIME))


def authenticated(db: Session, token: str, *, refresh=False, lock=False):
    if len(token) != 43 or not token.isascii():
        raise AuthError("session", 401)
    key = AuthSession.refresh_digest if refresh else AuthSession.access_digest
    query = (select(AuthSession).join(User).where(key == digest(token),
             AuthSession.revoked_at.is_(None), User.is_active))
    if refresh or lock:
        query = query.with_for_update(of=AuthSession)
    row = db.scalar(query)
    current = now()
    if not row or row.expires_at <= current or (not refresh and row.access_until <= current):
        raise AuthError("session", 401)
    return row


def profile(db: Session, user_id, *, photo=False):
    u, b, n, c = db.execute(
        select(User, Business, NationalRecord, CommercialRecord).select_from(User)
        .join(Business, Business.user_id == User.id)
        .join(NationalRecord, NationalRecord.id == User.national_registry_id)
        .join(CommercialRecord, CommercialRecord.id == Business.commercial_registry_id)
        .where(User.id == user_id, User.is_active)
    ).one()
    return Profile(id=u.id, business_id=b.id, email=u.email, phone=u.phone,
                   first_name=n.first_name, father_name=n.father_name, grandfather_name=n.grandfather_name,
                   family_name=n.family_name, nationality_code=n.nationality_code, date_of_birth=n.date_of_birth,
                   company_name=c.company_name, business_type=c.business_type, city=u.contact_city or c.city, address=u.contact_address or c.address,
                   avatar=b64encode(u.avatar).decode() if photo and u.avatar else None,
                   registration_country=c.registration_country, registration_number=c.registration_number)
