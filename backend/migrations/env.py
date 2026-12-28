from alembic import context
from sqlalchemy import create_engine, pool

from app.core.config import Settings
from app.database.base import Base
from app.models import accounts, auth, import_request, notification, offer, reference, registry, shipment  # noqa: F401

options = dict(target_metadata=Base.metadata, version_table_schema="migration_meta")


def run(connection):
    context.configure(connection=connection, **options)
    with context.begin_transaction():
        context.run_migrations()


provided = context.config.attributes.get("connection")
if context.is_offline_mode():
    context.configure(dialect_name="postgresql", literal_binds=True, **options)
    with context.begin_transaction():
        context.run_migrations()
elif provided is not None:
    run(provided)
else:
    engine = create_engine(Settings().database_url, poolclass=pool.NullPool,
                           connect_args={"connect_timeout": 5})
    with engine.connect() as connection:
        run(connection)
