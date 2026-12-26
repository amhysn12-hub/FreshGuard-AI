from uuid import UUID

from sqlalchemy import Boolean, CheckConstraint, ForeignKey, SmallInteger, String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.database.base import Base


class Labelled:
    name_en: Mapped[str] = mapped_column(String(100))
    name_ar: Mapped[str] = mapped_column(String(100))
    position: Mapped[int] = mapped_column(SmallInteger)


def common_checks():
    return (
        CheckConstraint("btrim(name_en) <> '' AND btrim(name_ar) <> ''", name="ck_labels"),
        CheckConstraint("position > 0", name="ck_position"),
    )


class Currency(Labelled, Base):
    __tablename__ = "currencies"
    code: Mapped[str] = mapped_column(String(3), primary_key=True)
    __table_args__ = (
        *common_checks(),
        UniqueConstraint("position"),
        CheckConstraint("code ~ '^[A-Z]{3}$'", name="ck_currency_code"),
    )


class Country(Labelled, Base):
    __tablename__ = "countries"
    code: Mapped[str] = mapped_column(String(2), primary_key=True)
    phone_code: Mapped[str] = mapped_column(String(4))
    currency_code: Mapped[str] = mapped_column(ForeignKey("currencies.code"))
    __table_args__ = (
        *common_checks(),
        UniqueConstraint("position"),
        CheckConstraint("code ~ '^[A-Z]{2}$'", name="ck_country_code"),
        CheckConstraint("phone_code ~ '^[1-9][0-9]{0,3}$'", name="ck_phone_code"),
    )


class Region(Labelled, Base):
    __tablename__ = "regions"
    id: Mapped[UUID] = mapped_column(primary_key=True)
    country_code: Mapped[str] = mapped_column(ForeignKey("countries.code"))
    __table_args__ = (
        *common_checks(),
        UniqueConstraint("country_code", "position"),
        UniqueConstraint("country_code", "name_en"),
        UniqueConstraint("country_code", "name_ar"),
        # Future shipping routes can reference both columns in a single FK.
        UniqueConstraint("country_code", "id"),
    )


class Product(Labelled, Base):
    __tablename__ = "products"
    id: Mapped[UUID] = mapped_column(primary_key=True)
    code: Mapped[str] = mapped_column(String(32), unique=True)
    image_key: Mapped[str] = mapped_column(String(200))
    is_active: Mapped[bool] = mapped_column(Boolean, server_default="true")
    __table_args__ = (
        *common_checks(),
        UniqueConstraint("position"),
        CheckConstraint("code ~ '^[a-z][a-z0-9_]*$'", name="ck_product_code"),
        CheckConstraint("btrim(image_key) <> ''", name="ck_image_key"),
    )
