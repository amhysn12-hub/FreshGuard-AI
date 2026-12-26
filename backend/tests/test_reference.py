"""Compare the local PostgreSQL reference catalogue against Flutter."""
from collections import defaultdict

from sqlalchemy import select, text
from sqlalchemy.orm import Session

from app.database.connection import engine
from app.models.reference import Country, Currency, Product, Region
from tests import flutter_reference as flutter


def test_countries_match_flutter():
    with Session(engine) as db:
        countries = db.scalars(select(Country).order_by(Country.position)).all()
        assert len(countries) == 13
        assert [(c.code, c.name_en, c.name_ar, c.phone_code) for c in countries] == flutter.countries()
        assert {c.code: c.currency_code for c in countries} == {
            "SA": "SAR", "AE": "AED", "KW": "KWD", "QA": "QAR", "BH": "BHD",
            "OM": "OMR", "JO": "JOD", "PS": "ILS", "SY": "SYP", "LB": "LBP",
            "IQ": "IQD", "EG": "EGP", "TR": "TRY",
        }


def test_each_region_matches_its_country():
    by_country = defaultdict(list)
    with Session(engine) as db:
        for region in db.scalars(select(Region).order_by(Region.country_code, Region.position)):
            by_country[region.country_code].append((region.name_en, region.name_ar))
    assert by_country == flutter.regions()
    assert len(by_country["JO"]) == 12
    assert len(by_country["EG"]) == 27
    assert sum(map(len, by_country.values())) == 227


def test_currency_codes_and_labels():
    with Session(engine) as db:
        rows = db.scalars(select(Currency).order_by(Currency.position)).all()
        assert len(rows) == 14
        assert [row.code for row in rows] == flutter.market_codes("currencies")
        assert all(row.name_en.strip() and row.name_ar.strip() for row in rows)


def test_products_and_images():
    with Session(engine) as db:
        items = db.scalars(select(Product).order_by(Product.position)).all()
        assert len(items) == 2 and all(item.is_active for item in items)
        assert [(p.code, p.name_en, p.name_ar, p.image_key) for p in items] == flutter.products()


def test_read_only_catalogue_and_ownership():
    with engine.connect() as db:
        assert not db.scalar(text("SELECT pg_has_role(current_user,'freshguard_migrator','MEMBER')"))
        assert db.scalar(text("SELECT rolcanlogin FROM pg_roles WHERE rolname='freshguard_migrator'")) is False
        for name in ("countries", "currencies", "regions", "products"):
            row = db.execute(text("""
                SELECT tableowner, has_table_privilege(current_user,tablename,'SELECT'),
                       has_table_privilege(current_user,tablename,'INSERT,UPDATE,DELETE,TRUNCATE')
                FROM pg_tables WHERE schemaname='public' AND tablename=:name
            """), {"name": name}).one()
            assert tuple(row) == ("freshguard_migrator", True, False)
