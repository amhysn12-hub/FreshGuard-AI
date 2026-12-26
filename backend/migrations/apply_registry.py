"""Run from backend once for local 5B. Credentials are prompted in the console."""
from getpass import getpass
import sys
import time

from alembic import command
from alembic.config import Config
from sqlalchemy import URL, create_engine, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.pool import NullPool

from migrations.bootstrap_reference import require


def check_constraints(db):
    person = "UPDATE mock_national_registry SET "
    company = "UPDATE mock_commercial_registry SET "
    one = " WHERE national_id='0000007001' AND nationality_code='JO'"
    two = " WHERE registration_number='FGJO001'"
    cases = (
        (person + "national_id='0000007002'" + one, "23505"),
        (person + "national_id='0000000000'" + one, "23514"),
        (person + "national_id='1234'" + one, "23514"),
        (person + "nationality_code='ZZ'" + one, "23503"),
        (person + "first_name=' '" + one, "23514"),
        (company + "registration_number='FGJO002'" + two, "23505"),
        (company + "registration_country='ZZ'" + two, "23503"),
        (company + "owner_registry_id='00000000-0000-0000-0000-000000000000'" + two, "23503"),
        (company + "expiry_date=registration_date" + two, "23514"),
        (company + "status='unknown'" + two, "23514"),
        (company + "business_type=6" + two, "23514"),
        (company + "city=' '" + two, "23514"),
    )
    for stmt, expected in cases:
        try:
            with db.begin_nested():
                db.execute(text(stmt))
                raise RuntimeError("Expected rejection missing")
        except IntegrityError as exc:
            require(exc.orig.sqlstate == expected, "Wrong constraint error")


def apply():
    url = URL.create("postgresql+psycopg", username="postgres", host="127.0.0.1",
                     port=5432, database="freshguard_db",
                     password=getpass("PostgreSQL admin password (hidden): "))
    engine = create_engine(url, poolclass=NullPool, hide_parameters=True,
                           connect_args={"connect_timeout": 6})
    with engine.begin() as db:
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        require(db.scalar(text("SELECT current_database()")) == "freshguard_db", "Wrong database")
        require(db.execute(text("SELECT version_num FROM migration_meta.alembic_version"))
                .scalar_one() == "0001_reference", "Expected 5A")
        config = Config("alembic.ini")
        config.attributes["connection"] = db
        command.upgrade(config, "0002_registry")
        check_constraints(db)
        require(db.scalar(text("""SELECT count(DISTINCT p.id) FROM mock_national_registry p
            JOIN mock_commercial_registry b ON p.id=b.owner_registry_id""")) == 133, "Owner mismatch")
        counts = db.execute(text("""SELECT nationality_code, count(*) FROM mock_national_registry p
            JOIN mock_commercial_registry b ON p.id=b.owner_registry_id
            WHERE p.is_active AND b.status='active'
              AND CURRENT_DATE BETWEEN registration_date AND expiry_date GROUP BY 1""")).all()
        require(len(counts) == 13 and all(n == 10 for _, n in counts), "Wrong totals")


if __name__ == "__main__":
    print("Fresh Guard | PostgreSQL | 5B demo registers")
    try:
        apply()
    except Exception as exc:
        state = getattr(getattr(exc, "orig", None), "sqlstate", None)
        print("Stopped:", type(exc).__name__, state or "")
        if isinstance(exc, RuntimeError):
            print(str(exc))
        time.sleep(6)
        sys.exit({"28P01": 11, "23505": 12, "42501": 13}.get(state, 1))
    print("5B committed. All 12 constraint checks passed.")
    time.sleep(2)
