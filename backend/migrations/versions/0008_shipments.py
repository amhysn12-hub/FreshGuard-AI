from alembic import op
import sqlalchemy as sa

revision = "0008_shipments"
down_revision = "0007_notifications"


def upgrade():
    op.create_unique_constraint("uq_request_id_status", "import_requests", ["id", "status"])
    op.drop_constraint("ck_notice_type", "notifications", type_="check")
    op.create_check_constraint("ck_notice_type", "notifications", "type IN ('request_received','request_cancelled','request_accepted','request_rejected','request_auto_rejected','shipment_dispatched','shipment_delivered','shipment_cancelled')")
    op.create_table('shipments',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('number', sa.BigInteger(), sa.Identity(always=True, start=100001), nullable=False),
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('request_status', sa.String(length=12), server_default='accepted', nullable=False),
    sa.Column('status', sa.String(length=12), server_default='pending', nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('shipped_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('delivered_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('cancelled_at', sa.DateTime(timezone=True), nullable=True),
    sa.CheckConstraint("\n            updated_at >= created_at AND (\n            (status='pending' AND updated_at=created_at AND shipped_at IS NULL AND\n                delivered_at IS NULL AND cancelled_at IS NULL) OR\n            (status='cancelled' AND cancelled_at IS NOT NULL AND updated_at=cancelled_at\n                AND shipped_at IS NULL AND delivered_at IS NULL) OR\n            (status='in_transit' AND shipped_at IS NOT NULL AND updated_at=shipped_at\n                AND delivered_at IS NULL AND cancelled_at IS NULL) OR\n            (status='delivered' AND shipped_at IS NOT NULL AND shipped_at>=created_at\n                AND delivered_at IS NOT NULL AND delivered_at>=shipped_at\n                AND updated_at=delivered_at AND cancelled_at IS NULL))\n        ", name='ck_shipment_state'),
    sa.CheckConstraint("request_status='accepted'", name='ck_shipment_accepted'),
    sa.ForeignKeyConstraint(['request_id', 'request_status'], ['import_requests.id', 'import_requests.status'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('number'),
    sa.UniqueConstraint('request_id')
    )
    op.create_table('shipment_events',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('number', sa.BigInteger(), sa.Identity(always=True), nullable=False),
    sa.Column('shipment_id', sa.Uuid(), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('event_type', sa.String(length=24), nullable=False),
    sa.Column('previous_status', sa.String(length=12), nullable=True),
    sa.Column('new_status', sa.String(length=12), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("\n            (event_type='created' AND actor_id IS NULL AND previous_status IS NULL AND new_status='pending')\n            OR (previous_status IS NOT NULL AND (\n              (previous_status='pending' AND new_status='in_transit' AND\n                ((event_type='auto_dispatched' AND actor_id IS NULL)\n                 OR (event_type='dispatched' AND actor_id IS NOT NULL)))\n              OR (previous_status='pending' AND new_status='cancelled' AND event_type='cancelled' AND actor_id IS NOT NULL)\n              OR (previous_status='in_transit' AND new_status='delivered' AND event_type='delivered' AND actor_id IS NOT NULL)))\n        ", name='ck_shipment_event'),
    sa.ForeignKeyConstraint(['actor_id'], ['users.id'], ),
    sa.ForeignKeyConstraint(['shipment_id'], ['shipments.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('number'),
    sa.UniqueConstraint('shipment_id', 'new_status', name='uq_shipment_event_state')
    )
    op.create_index('ix_shipment_pending', 'shipments', ['request_id'], unique=False, postgresql_where=sa.text("status='pending'"))
    op.execute("GRANT SELECT, INSERT ON shipments, shipment_events TO freshguard_app")
    op.execute("GRANT UPDATE(status, updated_at, shipped_at, delivered_at, cancelled_at) ON shipments TO freshguard_app")


def downgrade():
    op.drop_table("shipment_events")
    op.drop_table("shipments")
    op.drop_constraint("uq_request_id_status", "import_requests", type_="unique")
    op.drop_constraint("ck_notice_type", "notifications", type_="check")
    op.create_check_constraint("ck_notice_type", "notifications",
        "type IN ('request_received','request_cancelled','request_accepted','request_rejected','request_auto_rejected')")
