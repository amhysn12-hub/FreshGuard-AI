from alembic import op
import sqlalchemy as sa

revision = "0006_import_requests"
down_revision = "0005_offers"


def upgrade():
    op.create_table('import_requests',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('number', sa.BigInteger(), sa.Identity(always=True, start=100001), nullable=False),
    sa.Column('offer_id', sa.Uuid(), nullable=False),
    sa.Column('buyer_id', sa.Uuid(), nullable=False),
    sa.Column('buyer_name', sa.String(length=483), nullable=False),
    sa.Column('buyer_company', sa.String(length=200), nullable=False),
    sa.Column('buyer_phone', sa.String(length=16), nullable=False),
    sa.Column('buyer_country', sa.String(length=2), nullable=False),
    sa.Column('status', sa.String(length=12), server_default='pending', nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('closed_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('close_reason', sa.String(length=32), nullable=True),
    sa.CheckConstraint("(status='pending' AND closed_at IS NULL AND close_reason IS NULL) OR (closed_at IS NOT NULL AND closed_at >= created_at AND close_reason IS NOT NULL AND ((status='cancelled' AND close_reason='buyer_cancelled') OR (status='accepted' AND close_reason='seller_accepted') OR (status='rejected' AND close_reason IN ('seller_rejected','another_accepted'))))", name='ck_request_state'),
    sa.CheckConstraint("length(trim(buyer_name)) > 0 AND length(trim(buyer_company)) > 0 AND buyer_phone ~ '^[+][1-9][0-9]{6,14}$'", name='ck_request_contact'),
    sa.ForeignKeyConstraint(['buyer_country'], ['countries.code'], ),
    sa.ForeignKeyConstraint(['buyer_id'], ['users.id'], ),
    sa.ForeignKeyConstraint(['offer_id'], ['export_offers.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('number')
    )
    op.create_index('ix_request_buyer_number', 'import_requests', ['buyer_id', 'number'], unique=False)
    op.create_index('ix_request_offer_number', 'import_requests', ['offer_id', 'number'], unique=False)
    op.create_index('uq_request_non_cancelled', 'import_requests', ['offer_id', 'buyer_id'], unique=True, postgresql_where=sa.text("status <> 'cancelled'"))
    op.create_index('uq_request_winner', 'import_requests', ['offer_id'], unique=True, postgresql_where=sa.text("status = 'accepted'"))
    op.execute("GRANT SELECT, INSERT, UPDATE (status, closed_at, close_reason) "
               "ON public.import_requests TO freshguard_app")


def downgrade():
    op.drop_table("import_requests")
