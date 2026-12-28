"""Monitoring v1 schema. Changes require a new Alembic revision."""
from sqlalchemy import (Column as C, Table, Uuid, Integer, String, Float, Boolean,
    ForeignKey, DateTime, UniqueConstraint, CheckConstraint as Check, Index, text,
    ForeignKeyConstraint)
from sqlalchemy.dialects.postgresql import JSONB
from app.database.base import Base
from app.models.shipment import Shipment

meta = Base.metadata
stamp = DateTime(timezone=True)
sessions = Table("monitoring_sessions", meta,
    C("id", Uuid, primary_key=True),
    C("shipment_id", ForeignKey(Shipment.id), nullable=False, unique=True),
    C("started_by", ForeignKey("users.id"), nullable=False),
    C("scenario", String(20), nullable=False),
    C("mode", String(12), nullable=False),
    C("status", String(12), nullable=False),
    C("duration_seconds", Integer, nullable=False, server_default="120"),
    C("simulated_duration_hours", Integer, nullable=False, server_default="72"),
    C("created_at", stamp, nullable=False), C("started_at", stamp), C("finished_at", stamp),
    C("last_heartbeat_at", stamp), C("error_code", String(40)),
    C("model_version", String(64), nullable=False),
    Check("status IN ('queued','running','completed','failed')"),
    C("product", String(10), nullable=False, server_default="banana"),
    UniqueConstraint("id","product",name="uq_monitor_product"),
    Check("""(product='banana' AND mode IN ('dynamic','replay') AND scenario IN ('preventive','adaptive','emergency'))
 OR (product='apple' AND mode='replay' AND scenario IN ('healthy','mixed'))""",name="ck_monitor_scene"),
    Check("duration_seconds=120 AND simulated_duration_hours=72"),
    Check("(status IN ('completed','failed')) = (finished_at IS NOT NULL)"),
    Check("status NOT IN ('completed','running') OR started_at IS NOT NULL"),
    Index("ix_monitor_queue","status","created_at"))
readings = Table("monitoring_readings", meta,
    C("id", Uuid, primary_key=True),
    C("session_id", ForeignKey(sessions.c.id), nullable=False),
    C("elapsed_seconds", Integer, nullable=False), C("simulated_minutes", Integer, nullable=False),
    *(C(k+"_count", Integer, nullable=k not in ("detected","uncertain")) for k in
      ("detected","unripe","ripe","overripe","rotten","uncertain")),
    C("air_temperature", Float), C("ripeness_ratio", Float),
    C("filtered_ripeness", Float), C("mean_confidence", Float),
    C("quality_status", String(20), nullable=False), C("processing_ms", Float, nullable=False),
    C("image_key", String(90), nullable=False, unique=True), C("created_at", stamp, nullable=False),
    C("disease_counts", JSONB(none_as_null=True)),
    C("apple_assessment",JSONB(none_as_null=True)),
    C("product", String(10), nullable=False, server_default="banana"),
    UniqueConstraint("id","product",name="uq_reading_product"),
    ForeignKeyConstraint(["session_id","product"],[sessions.c.id,sessions.c.product],name="fk_monitor_product"),
    Check("""(product='banana' AND num_nonnulls(unripe_count,ripe_count,overripe_count,rotten_count,air_temperature)=5
 AND apple_assessment IS NULL AND disease_counts IS NULL)
 OR (product='apple' AND num_nonnulls(unripe_count,ripe_count,overripe_count,rotten_count,air_temperature,ripeness_ratio,filtered_ripeness,science)=0
 AND apple_assessment IS NOT NULL AND jsonb_typeof(apple_assessment)='object'
 AND apple_assessment ?& ARRAY['version','quality','known','suspected','ratio','status','action','event']
 AND disease_counts IS NOT NULL AND jsonb_typeof(disease_counts)='object'
 AND disease_counts - ARRAY['Healthy','Anthracnose','Black Pox','Powdery Mildew']='{}'::jsonb
 AND jsonb_typeof(disease_counts->'Healthy')='number' AND (disease_counts->>'Healthy') ~ '^[0-9]+$' AND jsonb_typeof(disease_counts->'Anthracnose')='number' AND (disease_counts->>'Anthracnose') ~ '^[0-9]+$' AND jsonb_typeof(disease_counts->'Black Pox')='number' AND (disease_counts->>'Black Pox') ~ '^[0-9]+$' AND jsonb_typeof(disease_counts->'Powdery Mildew')='number' AND (disease_counts->>'Powdery Mildew') ~ '^[0-9]+$'
 AND disease_counts ?& ARRAY['Healthy','Anthracnose','Black Pox','Powdery Mildew']
 AND detected_count=uncertain_count+(disease_counts->>'Healthy')::int+(disease_counts->>'Anthracnose')::int
 +(disease_counts->>'Black Pox')::int+(disease_counts->>'Powdery Mildew')::int)""",name="ck_reading_product"),
    C("science",JSONB(none_as_null=True)),
    Check("science IS NULL OR (jsonb_typeof(science)='object' AND science @> "
          """'{"version": 2}'::jsonb AND science ?& ARRAY['factors','weights','contributions','score','action'])""",
          name="ck_science_v2"),
    UniqueConstraint("session_id","elapsed_seconds"), UniqueConstraint("session_id","id"),
    Check("elapsed_seconds BETWEEN 0 AND 120 AND elapsed_seconds % 5=0 AND simulated_minutes=elapsed_seconds*36"),
    Check("least(unripe_count,ripe_count,overripe_count,rotten_count,uncertain_count)>=0"),
    Check("detected_count=unripe_count+ripe_count+overripe_count+rotten_count+uncertain_count"),
    Check("mean_confidence BETWEEN 0 AND 1 AND ripeness_ratio BETWEEN 0 AND 100 AND filtered_ripeness BETWEEN 0 AND 100"),
    Check("air_temperature BETWEEN -50 AND 80 AND processing_ms BETWEEN 0 AND 300000"),
    Check("disease_counts IS NULL OR jsonb_typeof(disease_counts)='object'"))
decisions = Table("cooling_decisions", meta,
    C("id", Uuid, primary_key=True), C("reading_id", ForeignKey(readings.c.id), unique=True, nullable=False),
    C("product", String(10), nullable=False, server_default="banana"),
    Check("product='banana'",name="ck_cooling_banana"),
    ForeignKeyConstraint(["reading_id","product"],[readings.c.id,readings.c.product],name="fk_cooling_product"),
    C("previous_target", Float, nullable=False), C("new_target", Float, nullable=False),
    C("reason", String(32), nullable=False), C("changed", Boolean, nullable=False),
    C("cooling_available", Boolean, nullable=False), C("created_at", stamp, nullable=False),
    Check("previous_target BETWEEN 13.5 AND 14 AND new_target BETWEEN 13.5 AND 14"))
alerts = Table("monitoring_alerts", meta,
    C("id", Uuid, primary_key=True), C("session_id", ForeignKey(sessions.c.id), nullable=False),
    C("reading_id", Uuid), C("type", String(32), nullable=False),
    C("severity", String(12), nullable=False), C("created_at", stamp, nullable=False),
    C("resolved_at", stamp), C("start_second", Integer, nullable=False), C("end_second", Integer),
    ForeignKeyConstraint(["session_id","reading_id"],[readings.c.session_id,readings.c.id]),
    Check("severity IN ('critical','warning','info')"),
    Check("start_second BETWEEN 0 AND 120 AND end_second BETWEEN start_second AND 120"),
    Index("uq_active_alert","session_id","type",unique=True,postgresql_where=text("resolved_at IS NULL")))
tables = [sessions, readings, decisions, alerts]

