"""Add product-specific monitoring. Downgrade refuses to discard apple data."""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects.postgresql import JSONB

revision = "0011_apple"
down_revision = "0010_science"
S, R, D = "monitoring_sessions", "monitoring_readings", "cooling_decisions"
thermal = ("unripe_count","ripe_count","overripe_count","rotten_count","air_temperature")
old_types = ("request_received","request_accepted","request_cancelled","request_rejected",
             "request_auto_rejected","shipment_dispatched","shipment_delivered","shipment_cancelled",
             "monitor_hot","monitor_cold","monitor_fault","monitor_worker","monitor_camera")
new_types = ('monitor_apple_watch', 'monitor_apple_review', 'monitor_apple_priority')
scene = """(product='banana' AND mode IN ('dynamic','replay') AND scenario IN ('preventive','adaptive','emergency'))
 OR (product='apple' AND mode='replay' AND scenario IN ('healthy','mixed'))"""
reading = """(product='banana' AND num_nonnulls(unripe_count,ripe_count,overripe_count,rotten_count,air_temperature)=5
 AND apple_assessment IS NULL AND disease_counts IS NULL)
 OR (product='apple' AND num_nonnulls(unripe_count,ripe_count,overripe_count,rotten_count,air_temperature,ripeness_ratio,filtered_ripeness,science)=0
 AND apple_assessment IS NOT NULL AND jsonb_typeof(apple_assessment)='object'
 AND apple_assessment ?& ARRAY['version','quality','known','suspected','ratio','status','action','event']
 AND disease_counts IS NOT NULL AND jsonb_typeof(disease_counts)='object'
 AND disease_counts - ARRAY['Healthy','Anthracnose','Black Pox','Powdery Mildew']='{}'::jsonb
 AND jsonb_typeof(disease_counts->'Healthy')='number' AND (disease_counts->>'Healthy') ~ '^[0-9]+$' AND jsonb_typeof(disease_counts->'Anthracnose')='number' AND (disease_counts->>'Anthracnose') ~ '^[0-9]+$' AND jsonb_typeof(disease_counts->'Black Pox')='number' AND (disease_counts->>'Black Pox') ~ '^[0-9]+$' AND jsonb_typeof(disease_counts->'Powdery Mildew')='number' AND (disease_counts->>'Powdery Mildew') ~ '^[0-9]+$'
 AND disease_counts ?& ARRAY['Healthy','Anthracnose','Black Pox','Powdery Mildew']
 AND detected_count=uncertain_count+(disease_counts->>'Healthy')::int+(disease_counts->>'Anthracnose')::int
 +(disease_counts->>'Black Pox')::int+(disease_counts->>'Powdery Mildew')::int)"""


def notices(types):
    op.drop_constraint("ck_notice_type","notifications",type_="check")
    op.create_check_constraint("ck_notice_type","notifications","type IN "+repr(types))


def upgrade():
    for table in (S,R,D):
        op.add_column(table,sa.Column("product",sa.String(10),nullable=False,server_default="banana"))
    original = op.get_bind().exec_driver_sql("""
        SELECT conname FROM pg_constraint
        WHERE conrelid='monitoring_sessions'::regclass AND contype='c'
        AND position('scenario' in pg_get_constraintdef(oid))>0
        AND position('mode' in pg_get_constraintdef(oid))>0
    """).scalar_one()
    op.drop_constraint(original,S,type_="check")
    op.create_check_constraint("ck_monitor_scene",S,scene)
    op.create_unique_constraint("uq_monitor_product",S,["id","product"])
    op.create_unique_constraint("uq_reading_product",R,["id","product"])
    op.create_foreign_key("fk_monitor_product",R,S,["session_id","product"],["id","product"])
    op.create_foreign_key("fk_cooling_product",D,R,["reading_id","product"],["id","product"])
    op.create_check_constraint("ck_cooling_banana",D,"product='banana'")
    for name in thermal:
        op.alter_column(R,name,nullable=True)
    op.add_column(R,sa.Column("apple_assessment",JSONB(none_as_null=True)))
    op.create_check_constraint("ck_reading_product",R,reading)
    notices(old_types+new_types)


def downgrade():
    if op.get_bind().exec_driver_sql("SELECT EXISTS(SELECT 1 FROM monitoring_sessions WHERE product='apple')").scalar():
        raise RuntimeError("Archive apple sessions before downgrade")
    notices(old_types)
    for name in thermal:
        op.alter_column(R,name,nullable=False)
    op.drop_column(R,"apple_assessment")
    for table in (D,R,S):
        op.drop_column(table,"product")
    op.create_check_constraint("ck_legacy_scene",S,"mode IN ('dynamic','replay') AND scenario IN ('preventive','adaptive','emergency')")
