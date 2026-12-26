from datetime import date
import json
from pathlib import Path
from uuid import UUID

from alembic import op
import sqlalchemy as sa

revision = "0002_registry"
down_revision = "0001_reference"


def upgrade():
    people = op.create_table('mock_national_registry',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('nationality_code', sa.String(length=2), nullable=False),
    sa.Column('national_id', sa.String(length=40), nullable=False),
    sa.Column('first_name', sa.String(length=120), nullable=False),
    sa.Column('father_name', sa.String(length=120), nullable=False),
    sa.Column('grandfather_name', sa.String(length=120), nullable=False),
    sa.Column('family_name', sa.String(length=120), nullable=False),
    sa.Column('date_of_birth', sa.Date(), nullable=False),
    sa.Column('is_active', sa.Boolean(), nullable=False),
    sa.CheckConstraint("family_name ~ '[A-Za-z].*[A-Za-z]'", name='ck_mock_family_name'),
    sa.CheckConstraint("father_name ~ '[A-Za-z].*[A-Za-z]'", name='ck_mock_father_name'),
    sa.CheckConstraint("first_name ~ '[A-Za-z].*[A-Za-z]'", name='ck_mock_first_name'),
    sa.CheckConstraint("grandfather_name ~ '[A-Za-z].*[A-Za-z]'", name='ck_mock_grandfather_name'),
    sa.CheckConstraint("national_id ~ '^[0-9]{3,40}$' AND national_id !~ '^0+$' AND length(national_id) = CASE nationality_code WHEN 'JO' THEN 10 WHEN 'SA' THEN 10 WHEN 'EG' THEN 14 WHEN 'AE' THEN 15 ELSE length(national_id) END", name='ck_mock_numeric_identity'),
    sa.ForeignKeyConstraint(['nationality_code'], ['countries.code'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('nationality_code', 'national_id')
    )
    companies = op.create_table('mock_commercial_registry',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('owner_registry_id', sa.Uuid(), nullable=False),
    sa.Column('registration_country', sa.String(length=2), nullable=False),
    sa.Column('registration_number', sa.String(length=100), nullable=False),
    sa.Column('company_name', sa.String(length=200), nullable=False),
    sa.Column('business_type', sa.SmallInteger(), nullable=False),
    sa.Column('city', sa.String(length=120), nullable=False),
    sa.Column('address', sa.String(length=300), nullable=False),
    sa.Column('registration_date', sa.Date(), nullable=False),
    sa.Column('expiry_date', sa.Date(), nullable=False),
    sa.Column('status', sa.String(length=12), nullable=False),
    sa.CheckConstraint("registration_number ~ '^[A-Z0-9]+$'", name='ck_mock_number'),
    sa.CheckConstraint("status IN ('active','suspended','expired')", name='ck_mock_status'),
    sa.CheckConstraint('business_type BETWEEN 0 AND 5', name='ck_mock_type'),
    sa.CheckConstraint('expiry_date > registration_date', name='ck_mock_dates'),
    sa.CheckConstraint('length(trim(company_name)) >= 2 AND length(trim(address)) >= 2 AND length(trim(city)) >= 2', name='ck_mock_business'),
    sa.ForeignKeyConstraint(['owner_registry_id'], ['mock_national_registry.id'], ),
    sa.ForeignKeyConstraint(['registration_country'], ['countries.code'], ),
    sa.PrimaryKeyConstraint('id'),
    sa.UniqueConstraint('registration_country', 'registration_number')
    )
    op.create_index(op.f('ix_mock_commercial_registry_owner_registry_id'), 'mock_commercial_registry', ['owner_registry_id'], unique=False)
    rows = json.loads((Path(__file__).resolve().parents[1] / 'data' / '0002_registry.json')
                      .read_text(encoding='utf8'))
    for item in rows:
        for record in item.values():
            for key in ('id', 'owner_registry_id'):
                if key in record:
                    record[key] = UUID(record[key])
            for key in ('date_of_birth', 'registration_date', 'expiry_date'):
                if key in record:
                    record[key] = date.fromisoformat(record[key])
    op.bulk_insert(people, [row['person'] for row in rows])
    op.bulk_insert(companies, [row['business'] for row in rows])
    op.execute('GRANT SELECT ON mock_national_registry, mock_commercial_registry TO freshguard_app')


def downgrade():
    op.drop_table('mock_commercial_registry')
    op.drop_table('mock_national_registry')
