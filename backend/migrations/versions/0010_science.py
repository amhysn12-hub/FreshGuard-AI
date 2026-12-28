"""Versioned factor telemetry. Legacy readings remain NULL."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects.postgresql import JSONB

revision="0010_science"
down_revision="0009_monitoring"


def upgrade():
    op.add_column("monitoring_readings",sa.Column("science",JSONB(none_as_null=True)))
    op.create_check_constraint("ck_science_v2","monitoring_readings",
        "science IS NULL OR (jsonb_typeof(science)='object' AND science @> "
        """'{"version": 2}'::jsonb AND science ?& ARRAY['factors','weights','contributions','score','action'])""")


def downgrade():
    if op.get_bind().scalar(sa.text("select exists(select 1 from monitoring_readings where science is not null)")):
        raise RuntimeError("Archive science telemetry first")
    op.drop_column("monitoring_readings","science")

