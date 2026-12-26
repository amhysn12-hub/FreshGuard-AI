"""Local demo registers. These records do not create accounts."""
from datetime import date
from uuid import UUID

from sqlalchemy import CheckConstraint, ForeignKey, SmallInteger, String, UniqueConstraint, select
from sqlalchemy.orm import Mapped, Session, mapped_column

from app.database.base import Base
from app.models.reference import Country


class NationalRecord(Base):
    __tablename__ = "mock_national_registry"
    id: Mapped[UUID] = mapped_column(primary_key=True)
    nationality_code: Mapped[str] = mapped_column(ForeignKey(Country.code))
    national_id: Mapped[str] = mapped_column(String(40))
    first_name: Mapped[str] = mapped_column(String(120))
    father_name: Mapped[str] = mapped_column(String(120))
    grandfather_name: Mapped[str] = mapped_column(String(120))
    family_name: Mapped[str] = mapped_column(String(120))
    date_of_birth: Mapped[date]
    is_active: Mapped[bool]
    __table_args__ = (
        UniqueConstraint("nationality_code", "national_id"),
        CheckConstraint(
            "national_id ~ '^[0-9]{3,40}$' AND national_id !~ '^0+$' AND "
            "length(national_id) = CASE nationality_code WHEN 'JO' THEN 10 WHEN 'SA' THEN 10 "
            "WHEN 'EG' THEN 14 WHEN 'AE' THEN 15 ELSE length(national_id) END",
            name="ck_mock_numeric_identity"),
        *(CheckConstraint(f"{field} ~ '[A-Za-z].*[A-Za-z]'", name=f"ck_mock_{field}")
          for field in ("first_name", "father_name", "grandfather_name", "family_name")),
    )


class CommercialRecord(Base):
    __tablename__ = "mock_commercial_registry"
    id: Mapped[UUID] = mapped_column(primary_key=True)
    owner_registry_id: Mapped[UUID] = mapped_column(ForeignKey(NationalRecord.id), index=True)
    registration_country: Mapped[str] = mapped_column(ForeignKey(Country.code))
    registration_number: Mapped[str] = mapped_column(String(100))
    company_name: Mapped[str] = mapped_column(String(200))
    business_type: Mapped[int] = mapped_column(SmallInteger)
    city: Mapped[str] = mapped_column(String(120))
    address: Mapped[str] = mapped_column(String(300))
    registration_date: Mapped[date]
    expiry_date: Mapped[date]
    status: Mapped[str] = mapped_column(String(12))
    __table_args__ = (
        UniqueConstraint("registration_country", "registration_number"),
        CheckConstraint("registration_number ~ '^[A-Z0-9]+$'", name="ck_mock_number"),
        CheckConstraint("business_type BETWEEN 0 AND 5", name="ck_mock_type"),
        CheckConstraint("expiry_date > registration_date", name="ck_mock_dates"),
        CheckConstraint("status IN ('active','suspended','expired')", name="ck_mock_status"),
        CheckConstraint("length(trim(company_name)) >= 2 AND length(trim(address)) >= 2 "
                        "AND length(trim(city)) >= 2", name="ck_mock_business"),
    )


def matches_registry(db: Session, *, nationality_code: str, national_id: str,
                     first_name: str, father_name: str, grandfather_name: str,
                     family_name: str, date_of_birth: date, registration_country: str,
                     registration_number: str, company_name: str, business_type: int,
                     city: str, address: str, on_date: date) -> bool:
    """Verify a validated registration against both registries on a server-supplied date."""
    n, c = NationalRecord, CommercialRecord
    age = on_date.year - date_of_birth.year - (
        (on_date.month, on_date.day) < (date_of_birth.month, date_of_birth.day))
    if not 18 <= age <= 120 or type(business_type) is not int:
        return False
    pair = db.execute(select(n, c).join(c, n.id == c.owner_registry_id).where(
        n.nationality_code == nationality_code, n.national_id == national_id, n.is_active,
        c.registration_country == registration_country,
        c.registration_number == registration_number.strip().upper(),
        c.status == "active", c.registration_date <= on_date, c.expiry_date >= on_date,
    )).one_or_none()
    if pair is None:
        return False
    person, business = pair
    if person.date_of_birth != date_of_birth or business.business_type != business_type:
        return False

    def clean(value):
        return " ".join(value.split()).casefold()

    return all(clean(a) == clean(b) for a, b in (
        (first_name, person.first_name), (father_name, person.father_name),
        (grandfather_name, person.grandfather_name), (family_name, person.family_name),
        (company_name, business.company_name), (city, business.city), (address, business.address),
    ))
