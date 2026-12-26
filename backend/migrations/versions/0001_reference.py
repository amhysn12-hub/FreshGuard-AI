"""Reference data for the Flutter markets and product catalogue."""
import json
from pathlib import Path
from uuid import UUID

import sqlalchemy as sa
from alembic import op

revision = "0001_reference"
down_revision = None
branch_labels = None
depends_on = None


def labels():
    return (
        sa.Column("name_en", sa.String(100), nullable=False),
        sa.Column("name_ar", sa.String(100), nullable=False),
        sa.Column("position", sa.SmallInteger, nullable=False),
        sa.CheckConstraint("btrim(name_en) <> '' AND btrim(name_ar) <> ''", name="ck_labels"),
        sa.CheckConstraint("position > 0", name="ck_position"),
    )


def upgrade():
    currency = op.create_table(
        "currencies", sa.Column("code", sa.String(3), primary_key=True),
        *labels(), sa.UniqueConstraint("position"),
        sa.CheckConstraint("code ~ '^[A-Z]{3}$'", name="ck_currency_code"),
    )
    country = op.create_table(
        "countries", sa.Column("code", sa.String(2), primary_key=True),
        sa.Column("phone_code", sa.String(4), nullable=False),
        sa.Column("currency_code", sa.String(3), sa.ForeignKey("currencies.code"), nullable=False),
        *labels(), sa.UniqueConstraint("position"),
        sa.CheckConstraint("code ~ '^[A-Z]{2}$'", name="ck_country_code"),
        sa.CheckConstraint("phone_code ~ '^[1-9][0-9]{0,3}$'", name="ck_phone_code"),
    )
    region = op.create_table(
        "regions", sa.Column("id", sa.Uuid, primary_key=True),
        sa.Column("country_code", sa.String(2), sa.ForeignKey("countries.code"), nullable=False),
        *labels(),
        sa.UniqueConstraint("country_code", "position"),
        sa.UniqueConstraint("country_code", "name_en"),
        sa.UniqueConstraint("country_code", "name_ar"),
        sa.UniqueConstraint("country_code", "id"),
    )
    product = op.create_table(
        "products", sa.Column("id", sa.Uuid, primary_key=True),
        sa.Column("code", sa.String(32), nullable=False, unique=True),
        sa.Column("image_key", sa.String(200), nullable=False),
        sa.Column("is_active", sa.Boolean, nullable=False, server_default="true"),
        *labels(), sa.UniqueConstraint("position"),
        sa.CheckConstraint("code ~ '^[a-z][a-z0-9_]*$'", name="ck_product_code"),
        sa.CheckConstraint("btrim(image_key) <> ''", name="ck_image_key"),
    )
    path = Path(__file__).resolve().parents[1] / "data/0001_reference.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    for table in (currency, country, region, product):
        rows = data[table.name]
        for row in rows:
            if "id" in row:
                row["id"] = UUID(row["id"])
        op.bulk_insert(table, rows)

    op.execute("GRANT SELECT ON currencies, countries, regions, products TO freshguard_app")


def downgrade():
    for name in ("products", "regions", "countries", "currencies"):
        op.drop_table(name)
