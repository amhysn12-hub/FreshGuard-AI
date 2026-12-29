"""Export contracts without starting the API or connecting to PostgreSQL."""
import json
import os
from pathlib import Path
os.environ.setdefault("DB_PASSWORD", "unused-for-metadata")
from sqlalchemy import UniqueConstraint
from app.main import app
from app.database.base import Base
from app.models import accounts, auth, import_request, monitoring, notification, offer, reference, registry, shipment

docs = Path(__file__).resolve().parents[1] / "docs"
api = docs / "api"
db = docs / "database"
api.mkdir(parents=True, exist_ok=True)
db.mkdir(parents=True, exist_ok=True)
spec = app.openapi()
(api / "openapi.json").write_text(json.dumps(spec, indent=2, ensure_ascii=False) + "\n", encoding="utf8")
rows = ["# HTTP API", "", "Generated from FastAPI by `python export_reference.py` in backend. "
        "See the [OpenAPI contract](openapi.json) for parameters, payloads and response types. "
        "For local interactive use open http://127.0.0.1:8000/docs. "
        "Bearer operations require the session access token. A token alone does not grant ownership of a shipment. "
        "A dash means no HTTP bearer declaration in OpenAPI. Login and refresh still require their request credentials.",
        "", "| Method | Path | Security | Operation |", "|---|---|---|---|"]
for path, methods in spec["paths"].items():
    for method, op in methods.items():
        security = "Bearer" if op.get("security") else "—"
        rows.append(f"| {method.upper()} | `{path}` | {security} | {op['summary']} |")
(api / "README.md").write_text("\n".join(rows)+"\n", encoding="utf8")
erd = ["# PostgreSQL data model", "", "## Entity relationships", "",
       "Each edge describes one foreign key. A circle indicates optional participation. "
       "Uniqueness is derived from unconditional key constraints. "
       "A partial index additionally permits at most one accepted request per offer. "
       "The service limits a completed simulation to 25 readings.", "", "```mermaid", "erDiagram"]
rows = ["", "## Foreign key map", "", "The diagram shows foreign key direction from child to parent. "
        "Each arrow denotes one constraint, including composite keys. "
        "The dictionary lists the ORM fields. See [migrations](../../backend/migrations/versions) "
        "for check constraints, partial indexes, database permissions and the authoritative schema. "
        "The Alembic metadata table is separate.", "", "```mermaid", "flowchart BT"]
fields = []
for t in Base.metadata.sorted_tables:
    fields += ["", "## "+t.name, "", "| Column | Type | Nullable | Keys |","|---|---|---|---|"]
    for col in t.columns:
        keys = (["PK"] if col.primary_key else []) + [f.target_fullname for f in col.foreign_keys]
        fields.append(f"| `{col.name}` | {col.type} | {'yes' if col.nullable else 'no'} | {', '.join(keys)} |")
    for fk in sorted(t.foreign_key_constraints, key=lambda f: tuple(f.column_keys)):
        unique_keys = [set(k.columns.keys()) for k in t.constraints if isinstance(k, UniqueConstraint)]
        unique_keys.append(set(t.primary_key.columns.keys()))
        left = "|o" if any(c.nullable for c in fk.columns) else "||"
        right = "o|" if any(key and key <= set(fk.column_keys) for key in unique_keys) else "o{"
        label = "_".join(fk.column_keys)
        erd.append(f'  {fk.referred_table.name} {left}..{right} {t.name} : "{label}"')
        rows.append(f"  {t.name} -->|{', '.join(fk.column_keys)}| {fk.referred_table.name}")
rows = erd + ["```"] + rows + ["```"] + fields
(db / "README.md").write_text("\n".join(rows)+"\n",encoding="utf8")
print(len(Base.metadata.tables), "tables,", sum(map(len,spec["paths"].values())), "operations")
