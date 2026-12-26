from alembic import op
import sqlalchemy as sa

revision = "0004_auth"
down_revision = "0003_accounts"


def upgrade():
    op.create_table('auth_sessions',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('user_id', sa.Uuid(), nullable=False),
    sa.Column('access_digest', sa.String(length=64), nullable=False),
    sa.Column('refresh_digest', sa.String(length=64), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
    sa.Column('access_until', sa.DateTime(timezone=True), nullable=False),
    sa.Column('expires_at', sa.DateTime(timezone=True), nullable=False),
    sa.Column('revoked_at', sa.DateTime(timezone=True), nullable=True),
    sa.CheckConstraint("access_digest ~ '^[a-f0-9]{64}$' AND refresh_digest ~ '^[a-f0-9]{64}$' AND access_digest <> refresh_digest", name='ck_session_digests'),
    sa.CheckConstraint('access_until <= expires_at AND created_at < expires_at', name='ck_session_dates'),
    sa.ForeignKeyConstraint(['user_id'], ['users.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('access_digest'),
    sa.UniqueConstraint('refresh_digest')
    )
    op.create_index(op.f('ix_auth_sessions_user_id'), 'auth_sessions', ['user_id'], unique=False)
    op.execute("GRANT SELECT, INSERT, UPDATE (access_digest, refresh_digest, access_until, revoked_at) "
               "ON public.auth_sessions TO freshguard_app")


def downgrade():
    op.drop_table("auth_sessions")
