from sqlalchemy import create_engine, text

from app.core.config import Settings

engine = create_engine(
    Settings().database_url,
    pool_pre_ping=True,
    pool_timeout=5,
    connect_args={"connect_timeout": 5, "application_name": "freshguard-api"},
    hide_parameters=True,
)


def check_database() -> bool:
    with engine.connect() as connection:
        return connection.scalar(text("SELECT 1")) == 1
