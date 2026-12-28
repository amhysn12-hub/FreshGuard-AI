"""Account contact overrides and private, normalized avatars."""
from alembic import op
import sqlalchemy as sa

revision="0012_profile"
down_revision="0011_apple"


def upgrade():
    op.add_column("users",sa.Column("contact_city",sa.String(120)))
    op.add_column("users",sa.Column("contact_address",sa.String(300)))
    op.add_column("users",sa.Column("avatar",sa.LargeBinary()))
    op.create_check_constraint("ck_contact_pair","users",
        "(contact_city IS NULL AND contact_address IS NULL) OR (contact_city IS NOT NULL AND contact_address IS NOT NULL AND length(trim(contact_city))>=2 AND length(trim(contact_address))>=2)")
    op.create_check_constraint("ck_avatar_size","users","octet_length(avatar) BETWEEN 1 AND 262144")
    op.execute("GRANT UPDATE(email,phone,password_hash,contact_city,contact_address,avatar) ON users TO freshguard_app")


def downgrade():
    if op.get_bind().exec_driver_sql("select exists(select 1 from users where contact_city is not null or avatar is not null)").scalar():
        raise RuntimeError("Archive contact overrides first")
    op.execute("REVOKE UPDATE(email,phone,password_hash,contact_city,contact_address,avatar) ON users FROM freshguard_app")
    for key in ("avatar","contact_address","contact_city"):
        op.drop_column("users",key)
