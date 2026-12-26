from alembic import op
import sqlalchemy as sa

revision = "0003_accounts"
down_revision = "0002_registry"


def upgrade():
    op.create_table('users',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('national_registry_id', sa.Uuid(), nullable=False),
    sa.Column('email', sa.String(length=254), nullable=False),
    sa.Column('phone', sa.String(length=16), nullable=False),
    sa.Column('password_hash', sa.String(length=255), nullable=False),
    sa.Column('is_active', sa.Boolean(), server_default=sa.true(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
    sa.CheckConstraint("email = lower(email) AND email ~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$'", name='ck_user_email'),
    sa.CheckConstraint("password_hash ~ '^[$]argon2id[$]v=19[$]m=[0-9]+,t=[0-9]+,p=[0-9]+[$][A-Za-z0-9+/]{22}[$][A-Za-z0-9+/]{43}$'", name='ck_user_hash'),
    sa.CheckConstraint("phone ~ '^[+][1-9][0-9]{6,14}$'", name='ck_user_phone'),
    sa.ForeignKeyConstraint(['national_registry_id'], ['mock_national_registry.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('email'),
    sa.UniqueConstraint('national_registry_id'),
    sa.UniqueConstraint('phone')
    )
    op.create_table('businesses',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('user_id', sa.Uuid(), nullable=False),
    sa.Column('commercial_registry_id', sa.Uuid(), nullable=False),
    sa.Column('created_at', sa.DateTime(timezone=True), server_default=sa.text('now()'), nullable=False),
    sa.ForeignKeyConstraint(['commercial_registry_id'], ['mock_commercial_registry.id'], ),
    sa.ForeignKeyConstraint(['user_id'], ['users.id'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('commercial_registry_id'),
    sa.UniqueConstraint('user_id')
    )
    op.execute("""
        CREATE FUNCTION public.check_demo_business() RETURNS trigger
        LANGUAGE plpgsql SET search_path = pg_catalog, public AS $body$
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM public.users u
                JOIN public.mock_national_registry n ON n.id = u.national_registry_id
                JOIN public.mock_commercial_registry c ON c.owner_registry_id = n.id
                WHERE u.id = NEW.user_id AND c.id = NEW.commercial_registry_id
                  AND n.is_active AND c.status = 'active'
                  AND CURRENT_DATE BETWEEN c.registration_date AND c.expiry_date
                  AND n.date_of_birth <= (CURRENT_DATE - INTERVAL '18 years')::date
                  AND n.date_of_birth > (CURRENT_DATE - INTERVAL '121 years')::date
            ) THEN
                RAISE EXCEPTION 'Invalid registered business or owner' USING ERRCODE = '23514';
            END IF;
            RETURN NEW;
        END;
        $body$
    """)
    op.execute("""
        CREATE TRIGGER check_business BEFORE INSERT OR UPDATE ON public.businesses
        FOR EACH ROW EXECUTE FUNCTION public.check_demo_business()
    """)
    op.execute("""
        CREATE FUNCTION public.check_demo_account() RETURNS trigger
        LANGUAGE plpgsql SET search_path = pg_catalog, public AS $body$
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM public.businesses b WHERE b.user_id = NEW.id) THEN
                RAISE EXCEPTION 'Business required' USING ERRCODE = '23514';
            END IF;
            RETURN NULL;
        END;
        $body$
    """)
    op.execute("""
        CREATE CONSTRAINT TRIGGER require_business AFTER INSERT ON public.users
        DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION public.check_demo_account()
    """)
    op.execute("GRANT SELECT, INSERT ON public.users, public.businesses TO freshguard_app")


def downgrade():
    op.execute("DROP TRIGGER require_business ON public.users")
    op.drop_table("businesses")
    op.drop_table("users")
    op.execute("DROP FUNCTION public.check_demo_business()")
    op.execute("DROP FUNCTION public.check_demo_account()")
