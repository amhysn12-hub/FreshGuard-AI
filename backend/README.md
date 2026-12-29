# Local API and PostgreSQL

These steps target a **new dedicated local PostgreSQL 18 cluster** on Windows. Never initialize an existing deployment with a demo bootstrap. The 12 Alembic revisions create [18 application tables](../docs/database). Do not use a superuser for the running application.

## First installation

Resolve [Flutter packages](../frontend/README.md) first. In a PowerShell terminal in `backend` use CPython 3.12.

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -e ".[test]"
.\.venv\Scripts\python.exe -m pip check
```

In a separate **psql** session as the local postgres administrator on the new cluster, run these commands once. The password prompt sets the private application login.

```sql
CREATE ROLE freshguard_app LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
\password freshguard_app
CREATE DATABASE freshguard_db;
REVOKE ALL ON DATABASE freshguard_db FROM PUBLIC;
GRANT CONNECT ON DATABASE freshguard_db TO freshguard_app;
\connect freshguard_db
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
```

Create a private `.env` in backend following [.env.example](.env.example). Set DB_PASSWORD to the application password. The default port is 5432. For a different local port set DB_PORT and pass the same `--port` to the installer. Keep the administrator password out of this file.

```powershell
.\.venv\Scripts\python.exe -m migrations.install_empty
```

Enter the postgres administrator password at the hidden prompt. The installer creates the restricted migration role, upgrades through `0012_profile` in one transaction and checks the seed counts. It refuses an existing schema or migration role. Historical phase-specific migration scripts are for development history. Do not chain those scripts after this installation.

## Emulator server

Install the [AI runtime](../ai/README.md) first, then from backend run

```powershell
$env:FG_AI_PYTHON = (Resolve-Path ..\ai\.venv\Scripts\python.exe).Path
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Check [health](http://127.0.0.1:8000/health) and [Swagger](http://127.0.0.1:8000/docs). The normal app lifespan starts the shipment scheduler and monitoring queue consumer. Use one API process for the demo. Do not start a second manual worker. The bridge starts inference on demand.

## Physical device gateway

On a trusted Windows Wi-Fi network, use the same FG_AI_PYTHON setting. For a new installation only, run `.\.venv\Scripts\python.exe lan_identity.py` once. Keep the generated server key private under the Windows user profile. The certificate is tied to that installation.

Review [lan_firewall.ps1](lan_firewall.ps1) before administrative use. It changes inbound Windows firewall rules for the gateway executable on local wireless subnets, TCP 8443. In an elevated shell from backend, only on a machine you administer, use

```powershell
$python = .\.venv\Scripts\python.exe -c "import sys; print(sys._base_executable)"
.\lan_firewall.ps1 -PythonPath $python
```

Return to the regular terminal. Use `.\.venv\Scripts\python.exe -B system_launcher.py` instead of the standalone Uvicorn command. Check the three service indicators and leave the console open. Press Q to stop the launcher. See [Android setup](../frontend/README.md#physical-android-devices). Never expose PostgreSQL or the loopback API to other devices.

## Reference

[API catalogue](../docs/api) · [OpenAPI JSON](../docs/api/openapi.json) · [ERD](../docs/database) · [System flow](../docs/architecture). Regenerate the API catalogue and table dictionary from backend using `.\.venv\Scripts\python.exe -B export_reference.py`. This imports model metadata without opening a database connection.
