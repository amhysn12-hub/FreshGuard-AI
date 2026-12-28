"""One trader account and one registered business per demo identity."""
from datetime import datetime
import re
import unicodedata
from uuid import UUID, uuid4

from argon2 import PasswordHasher, Type
from argon2.exceptions import InvalidHashError, VerificationError
from email_validator import EmailNotValidError, validate_email
import phonenumbers
from sqlalchemy import (LargeBinary, Boolean, CheckConstraint, DateTime, ForeignKey, String, func,
                        select, true)
from sqlalchemy.orm import Mapped, Session, mapped_column

from app.database.base import Base
from app.models.reference import Country
from app.models.registry import CommercialRecord, NationalRecord, matches_registry

_hasher = PasswordHasher(type=Type.ID)


class User(Base):
    __tablename__ = "users"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    national_registry_id: Mapped[UUID] = mapped_column(ForeignKey(NationalRecord.id), unique=True)
    contact_city: Mapped[str | None] = mapped_column(String(120))
    contact_address: Mapped[str | None] = mapped_column(String(300))
    avatar: Mapped[bytes | None] = mapped_column(LargeBinary, deferred=True)
    email: Mapped[str] = mapped_column(String(254), unique=True)
    phone: Mapped[str] = mapped_column(String(16), unique=True)
    password_hash: Mapped[str] = mapped_column(String(255), deferred=True)
    is_active: Mapped[bool] = mapped_column(Boolean, server_default=true())
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    __table_args__ = (
        CheckConstraint("(contact_city IS NULL AND contact_address IS NULL) OR (contact_city IS NOT NULL AND contact_address IS NOT NULL AND length(trim(contact_city))>=2 AND length(trim(contact_address))>=2)",name="ck_contact_pair"),
        CheckConstraint("octet_length(avatar) BETWEEN 1 AND 262144",name="ck_avatar_size"),
        CheckConstraint("email = lower(email) AND email ~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$'",
                        name="ck_user_email"),
        CheckConstraint("phone ~ '^[+][1-9][0-9]{6,14}$'", name="ck_user_phone"),
        CheckConstraint("password_hash ~ '^[$]argon2id[$]v=19[$]m=[0-9]+,t=[0-9]+,p=[0-9]+"
                        "[$][A-Za-z0-9+/]{22}[$][A-Za-z0-9+/]{43}$'", name="ck_user_hash"),
    )


class Business(Base):
    __tablename__ = "businesses"
    id: Mapped[UUID] = mapped_column(primary_key=True, default=uuid4)
    user_id: Mapped[UUID] = mapped_column(ForeignKey(User.id), unique=True)
    commercial_registry_id: Mapped[UUID] = mapped_column(ForeignKey(CommercialRecord.id), unique=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


def hash_password(password: str) -> str:
    if (not isinstance(password, str) or not 15 <= len(password) <= 32
            or not any(unicodedata.category(c)[0] in ('P','S') for c in password)
            or any(c.isdecimal() and not c.isascii() for c in password)
            or any(not re.search(pattern, password) for pattern in ("[A-Z]", "[a-z]", "[0-9]"))):
        raise ValueError("Invalid password")
    return _hasher.hash(password)


def verify_password(encoded: str, password: str) -> bool:
    try:
        return _hasher.verify(encoded, password)
    except (InvalidHashError, VerificationError):
        return False


def normalize_email(value: str) -> str:
    try:
        return validate_email(value.strip(), check_deliverability=False,
                              allow_smtputf8=False).ascii_email.lower()
    except EmailNotValidError:
        raise ValueError("Invalid email") from None


def normalize_phone(value: str, country: str) -> str:
    if not re.fullmatch(r"\+?[0-9]{7,15}", value):
        raise ValueError("Invalid phone")
    try:
        number = phonenumbers.parse(value, country)
    except phonenumbers.NumberParseException:
        raise ValueError("Invalid phone") from None
    if (not phonenumbers.is_valid_number_for_region(number, country)
            or phonenumbers.number_type(number) not in (phonenumbers.PhoneNumberType.MOBILE,
                                                        phonenumbers.PhoneNumberType.FIXED_LINE_OR_MOBILE)):
        raise ValueError("Invalid phone")
    local = phonenumbers.national_significant_number(number)
    international = phonenumbers.format_number(number, phonenumbers.PhoneNumberFormat.E164)
    if value not in (local, "0" + local, international):
        raise ValueError("Invalid phone")
    return international


def create_account(db: Session, *, email: str, phone: str, phone_country: str,
                   password: str, registry: dict) -> tuple[User, Business]:
    """Write both rows in a savepoint. The caller owns the outer transaction."""
    email = normalize_email(email)
    if db.get(Country, phone_country) is None:
        raise ValueError("Unsupported phone country")
    phone = normalize_phone(phone, phone_country)
    today = db.scalar(select(func.current_date()))
    if not matches_registry(db, on_date=today, **registry):
        raise ValueError("Registration does not match the demo registers")
    n, c = NationalRecord, CommercialRecord
    owner, company = db.execute(select(n.id, c.id).join(c, c.owner_registry_id == n.id).where(
        n.nationality_code == registry["nationality_code"], n.national_id == registry["national_id"],
        c.registration_country == registry["registration_country"],
        c.registration_number == registry["registration_number"].strip().upper(),
    )).one()
    user = User(national_registry_id=owner, email=email, phone=phone,
                password_hash=hash_password(password))
    with db.begin_nested():
        db.add(user)
        db.flush()
        business = Business(user_id=user.id, commercial_registry_id=company)
        db.add(business)
        db.flush()
    return user, business
