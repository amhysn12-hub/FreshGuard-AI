from alembic import op
import sqlalchemy as sa

revision = "0005_offers"
down_revision = "0004_auth"


def upgrade():
    op.create_table('export_offers',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('number', sa.BigInteger(), sa.Identity(always=True, start=100001), nullable=False),
    sa.Column('seller_id', sa.Uuid(), nullable=False),
    sa.Column('publication_key', sa.Uuid(), nullable=False),
    sa.Column('seller_name', sa.String(length=241), nullable=False),
    sa.Column('company', sa.String(length=200), nullable=False),
    sa.Column('product', sa.String(length=32), nullable=False),
    sa.Column('origin', sa.String(length=2), nullable=False),
    sa.Column('packing', sa.String(length=10), nullable=False),
    sa.Column('departure', sa.String(length=2), nullable=False),
    sa.Column('from_region', sa.String(length=100), nullable=False),
    sa.Column('destination', sa.String(length=2), nullable=False),
    sa.Column('to_region', sa.String(length=100), nullable=False),
    sa.Column('ship_date', sa.Date(), nullable=False),
    sa.Column('arrival_date', sa.Date(), nullable=False),
    sa.Column('currency', sa.String(length=3), nullable=False),
    sa.Column('quantity_tons', sa.Numeric(), nullable=False),
    sa.Column('price_per_ton', sa.Numeric(), nullable=False),
    sa.Column('total_price', sa.Numeric(precision=10, scale=2), sa.Computed('round(price_per_ton * quantity_tons, 2)', persisted=True), nullable=False),
    sa.Column('published_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("expires_at = published_at + interval '48 hours'", name='ck_offer_expiry'),
    sa.CheckConstraint("packing IN ('crates','cartons','other')", name='ck_offer_packing'),
    sa.CheckConstraint("ship_date > (expires_at AT TIME ZONE 'Asia/Amman')::date AND ship_date <= (published_at AT TIME ZONE 'Asia/Amman')::date + 90", name='ck_offer_shipping'),
    sa.CheckConstraint('arrival_date - ship_date BETWEEN 0 AND 30', name='ck_offer_arrival'),
    sa.CheckConstraint('departure <> destination', name='ck_offer_route'),
    sa.CheckConstraint('price_per_ton BETWEEN 0.01 AND 1000000 AND scale(price_per_ton) <= 2', name='ck_offer_price'),
    sa.CheckConstraint('quantity_tons BETWEEN 10 AND 40 AND scale(quantity_tons) <= 3', name='ck_offer_quantity'),
    sa.ForeignKeyConstraint(['currency'], ['currencies.code'], ),
    sa.ForeignKeyConstraint(['departure', 'from_region'], ['regions.country_code', 'regions.name_en'], ),
    sa.ForeignKeyConstraint(['destination', 'to_region'], ['regions.country_code', 'regions.name_en'], ),
    sa.ForeignKeyConstraint(['origin'], ['countries.code'], ),
    sa.ForeignKeyConstraint(['product'], ['products.code'], ),
    sa.ForeignKeyConstraint(['seller_id'], ['users.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('number'),
    sa.UniqueConstraint('seller_id', 'publication_key', name='uq_offer_publication')
    )
    op.create_index('ix_offer_expiry', 'export_offers', ['expires_at'], unique=False)
    op.create_index('ix_offer_seller_number', 'export_offers', ['seller_id', 'number'], unique=False)
    op.execute("GRANT SELECT, INSERT ON public.export_offers TO freshguard_app")


def downgrade():
    op.drop_table("export_offers")
