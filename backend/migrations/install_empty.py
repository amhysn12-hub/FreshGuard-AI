"""Provision the reviewed schema on an EMPTY dedicated local instance only."""
import argparse
from getpass import getpass

from alembic import command
from alembic.config import Config
from sqlalchemy import URL, create_engine, text


def install(admin):
    with admin.begin() as db:
        if db.scalar(text("SELECT current_database()")) != "freshguard_db":
            raise RuntimeError("Wrong database")
        if db.scalar(text("""SELECT EXISTS (
            SELECT FROM pg_class WHERE relnamespace='public'::regnamespace
            UNION ALL SELECT FROM pg_namespace WHERE nspname='migration_meta'
            UNION ALL SELECT FROM pg_roles WHERE rolname='freshguard_migrator')""")):
            raise RuntimeError("Use an empty database and a new cluster without a migrator role")
        if not db.scalar(text("""SELECT EXISTS (SELECT FROM pg_roles WHERE
            rolname='freshguard_app' AND rolcanlogin AND NOT (rolsuper OR rolcreatedb
            OR rolcreaterole OR rolreplication OR rolbypassrls OR
            has_database_privilege(oid,current_database(),'CREATE') OR
            has_database_privilege(oid,current_database(),'TEMP') OR
            has_schema_privilege(oid,'public','CREATE')))""")):
            raise RuntimeError("Create a restricted freshguard_app login as described in README")
        db.exec_driver_sql("CREATE ROLE freshguard_migrator NOLOGIN NOINHERIT")
        db.exec_driver_sql("CREATE SCHEMA migration_meta AUTHORIZATION freshguard_migrator")
        db.exec_driver_sql("GRANT USAGE, CREATE ON SCHEMA public TO freshguard_migrator")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_migrator")
        db.exec_driver_sql("SET LOCAL search_path TO public")
        config = Config("alembic.ini")
        config.attributes["connection"] = db
        command.upgrade(config, "0012_profile")
        db.exec_driver_sql("GRANT USAGE ON SCHEMA migration_meta TO freshguard_app")
        db.exec_driver_sql("GRANT SELECT ON migration_meta.alembic_version TO freshguard_app")
        db.exec_driver_sql("SET LOCAL ROLE freshguard_app")
        if db.scalar(text("SELECT version_num FROM migration_meta.alembic_version")) != "0012_profile":
            raise RuntimeError("Unexpected revision")
        for table, expected in (("countries", 13), ("regions", 227), ("products", 2),
                                ("currencies", 14), ("users", 0)):
            if db.scalar(text(f"SELECT count(*) FROM {table}")) != expected:
                raise RuntimeError(f"Unexpected seed data in {table}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=5432)
    args = parser.parse_args()
    url = URL.create("postgresql+psycopg", username="postgres", host="127.0.0.1",
                     port=args.port, database="freshguard_db",
                     password=getpass("Local postgres password: "))
    install(create_engine(url, hide_parameters=True))
    print("Installed 0012_profile")
