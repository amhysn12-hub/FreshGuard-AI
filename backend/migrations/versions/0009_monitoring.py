from alembic import op
import sqlalchemy as sa

revision = "0009_monitoring"
down_revision = "0008_shipments"
original = "'request_received','request_cancelled','request_accepted','request_rejected','request_auto_rejected','shipment_dispatched','shipment_delivered','shipment_cancelled'"
extra = "'monitor_hot','monitor_cold','monitor_fault','monitor_worker','monitor_camera'"


def upgrade():
    for ddl in schema:
        op.execute(ddl)
    op.drop_constraint("uq_notice_event","notifications",type_="unique")
    op.drop_constraint("ck_notice_type","notifications",type_="check")
    op.add_column("notifications",sa.Column("monitoring_alert_id",sa.Uuid()))
    op.create_foreign_key("fk_notice_alert","notifications","monitoring_alerts",["monitoring_alert_id"],["id"])
    op.create_unique_constraint("uq_notice_alert","notifications",["monitoring_alert_id","recipient_id"])
    op.create_index("uq_notice_event","notifications",["request_id","type"],unique=True,
                    postgresql_where=sa.text("monitoring_alert_id IS NULL"))
    op.create_check_constraint("ck_notice_monitor","notifications","(type LIKE 'monitor_%') = (monitoring_alert_id IS NOT NULL)")
    op.create_check_constraint("ck_notice_type","notifications",f"type IN ({original},{extra})")
    op.execute("GRANT SELECT,INSERT ON monitoring_sessions,monitoring_readings,cooling_decisions,monitoring_alerts TO freshguard_app")
    op.execute("GRANT UPDATE(status,started_at,finished_at,last_heartbeat_at,error_code,mode) ON monitoring_sessions TO freshguard_app")
    op.execute("GRANT UPDATE(resolved_at,end_second) ON monitoring_alerts TO freshguard_app")


def downgrade():
    if op.get_bind().scalar(sa.text("SELECT EXISTS(SELECT 1 FROM monitoring_sessions)")):
        raise RuntimeError("Monitoring data exists. Archive it before downgrade.")
    op.drop_index("uq_notice_event",table_name="notifications")
    op.drop_constraint("ck_notice_type","notifications")
    op.drop_column("notifications","monitoring_alert_id")
    op.create_unique_constraint("uq_notice_event","notifications",["request_id","type"])
    op.create_check_constraint("ck_notice_type","notifications",f"type IN ({original})")
    for name in ("monitoring_alerts","cooling_decisions","monitoring_readings","monitoring_sessions"):
        op.drop_table(name)


schema = [
"""CREATE TABLE monitoring_sessions (
	id UUID NOT NULL, 
	shipment_id UUID NOT NULL, 
	started_by UUID NOT NULL, 
	scenario VARCHAR(20) NOT NULL, 
	mode VARCHAR(12) NOT NULL, 
	status VARCHAR(12) NOT NULL, 
	duration_seconds INTEGER DEFAULT '120' NOT NULL, 
	simulated_duration_hours INTEGER DEFAULT '72' NOT NULL, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	started_at TIMESTAMP WITH TIME ZONE, 
	finished_at TIMESTAMP WITH TIME ZONE, 
	last_heartbeat_at TIMESTAMP WITH TIME ZONE, 
	error_code VARCHAR(40), 
	model_version VARCHAR(64) NOT NULL, 
	PRIMARY KEY (id), 
	CHECK (status IN ('queued','running','completed','failed')), 
	CHECK (mode IN ('dynamic','replay') AND scenario IN ('preventive','adaptive','emergency')), 
	CHECK (duration_seconds=120 AND simulated_duration_hours=72), 
	CHECK ((status IN ('completed','failed')) = (finished_at IS NOT NULL)), 
	CHECK (status NOT IN ('completed','running') OR started_at IS NOT NULL), 
	UNIQUE (shipment_id), 
	FOREIGN KEY(shipment_id) REFERENCES shipments (id), 
	FOREIGN KEY(started_by) REFERENCES users (id)
)""",
"""CREATE INDEX ix_monitor_queue ON monitoring_sessions (status, created_at)""",
"""CREATE TABLE monitoring_readings (
	id UUID NOT NULL, 
	session_id UUID NOT NULL, 
	elapsed_seconds INTEGER NOT NULL, 
	simulated_minutes INTEGER NOT NULL, 
	detected_count INTEGER NOT NULL, 
	unripe_count INTEGER NOT NULL, 
	ripe_count INTEGER NOT NULL, 
	overripe_count INTEGER NOT NULL, 
	rotten_count INTEGER NOT NULL, 
	uncertain_count INTEGER NOT NULL, 
	air_temperature FLOAT NOT NULL, 
	ripeness_ratio FLOAT, 
	filtered_ripeness FLOAT, 
	mean_confidence FLOAT, 
	quality_status VARCHAR(20) NOT NULL, 
	processing_ms FLOAT NOT NULL, 
	image_key VARCHAR(90) NOT NULL, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	disease_counts JSONB, 
	PRIMARY KEY (id), 
	UNIQUE (session_id, elapsed_seconds), 
	UNIQUE (session_id, id), 
	CHECK (elapsed_seconds BETWEEN 0 AND 120 AND elapsed_seconds % 5=0 AND simulated_minutes=elapsed_seconds*36), 
	CHECK (least(unripe_count,ripe_count,overripe_count,rotten_count,uncertain_count)>=0), 
	CHECK (detected_count=unripe_count+ripe_count+overripe_count+rotten_count+uncertain_count), 
	CHECK (mean_confidence BETWEEN 0 AND 1 AND ripeness_ratio BETWEEN 0 AND 100 AND filtered_ripeness BETWEEN 0 AND 100), 
	CHECK (air_temperature BETWEEN -50 AND 80 AND processing_ms BETWEEN 0 AND 300000), 
	CHECK (disease_counts IS NULL OR jsonb_typeof(disease_counts)='object'), 
	FOREIGN KEY(session_id) REFERENCES monitoring_sessions (id), 
	UNIQUE (image_key)
)""",
"""CREATE TABLE cooling_decisions (
	id UUID NOT NULL, 
	reading_id UUID NOT NULL, 
	previous_target FLOAT NOT NULL, 
	new_target FLOAT NOT NULL, 
	reason VARCHAR(32) NOT NULL, 
	changed BOOLEAN NOT NULL, 
	cooling_available BOOLEAN NOT NULL, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	PRIMARY KEY (id), 
	CHECK (previous_target BETWEEN 13.5 AND 14 AND new_target BETWEEN 13.5 AND 14), 
	UNIQUE (reading_id), 
	FOREIGN KEY(reading_id) REFERENCES monitoring_readings (id)
)""",
"""CREATE TABLE monitoring_alerts (
	id UUID NOT NULL, 
	session_id UUID NOT NULL, 
	reading_id UUID, 
	type VARCHAR(32) NOT NULL, 
	severity VARCHAR(12) NOT NULL, 
	created_at TIMESTAMP WITH TIME ZONE NOT NULL, 
	resolved_at TIMESTAMP WITH TIME ZONE, 
	start_second INTEGER NOT NULL, 
	end_second INTEGER, 
	PRIMARY KEY (id), 
	FOREIGN KEY(session_id, reading_id) REFERENCES monitoring_readings (session_id, id), 
	CHECK (severity IN ('critical','warning','info')), 
	CHECK (start_second BETWEEN 0 AND 120 AND end_second BETWEEN start_second AND 120), 
	FOREIGN KEY(session_id) REFERENCES monitoring_sessions (id)
)""",
"""CREATE UNIQUE INDEX uq_active_alert ON monitoring_alerts (session_id, type) WHERE resolved_at IS NULL""",
]
