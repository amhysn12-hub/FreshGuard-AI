from alembic import op
import sqlalchemy as sa

revision = "0007_notifications"
down_revision = "0006_import_requests"


def upgrade():
    op.create_table('notifications',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('number', sa.BigInteger(), sa.Identity(always=True), nullable=False),
    sa.Column('recipient_id', sa.Uuid(), nullable=False),
    sa.Column('actor_id', sa.Uuid(), nullable=True),
    sa.Column('request_id', sa.Uuid(), nullable=False),
    sa.Column('type', sa.String(length=32), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('read_at', sa.DateTime(timezone=True), nullable=True),
    sa.Column('deleted_at', sa.DateTime(timezone=True), nullable=True),
    sa.CheckConstraint("type IN ('request_received','request_cancelled','request_accepted','request_rejected','request_auto_rejected')", name='ck_notice_type'),
    sa.CheckConstraint('deleted_at IS NULL OR deleted_at >= created_at', name='ck_notice_deleted'),
    sa.CheckConstraint('read_at IS NULL OR read_at >= created_at', name='ck_notice_read'),
    sa.CheckConstraint('recipient_id <> actor_id', name='ck_notice_actor'),
    sa.ForeignKeyConstraint(['actor_id'], ['users.id'], ),
    sa.ForeignKeyConstraint(['recipient_id'], ['users.id'], ),
    sa.ForeignKeyConstraint(['request_id'], ['import_requests.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('number'),
    sa.UniqueConstraint('request_id', 'type', name='uq_notice_event')
    )
    op.create_index('ix_notice_inbox', 'notifications', ['recipient_id', 'number'], unique=False, postgresql_where=sa.text('deleted_at IS NULL'))
    op.execute("GRANT SELECT, INSERT, UPDATE (read_at, deleted_at) "
               "ON public.notifications TO freshguard_app")


def downgrade():
    op.drop_table("notifications")
