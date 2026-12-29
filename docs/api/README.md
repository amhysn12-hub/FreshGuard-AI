# HTTP API

Generated from FastAPI by `python export_reference.py` in backend. See the [OpenAPI contract](openapi.json) for parameters, payloads and response types. For local interactive use open http://127.0.0.1:8000/docs. Bearer operations require the session access token. A token alone does not grant ownership of a shipment. A dash means no HTTP bearer declaration in OpenAPI. Login and refresh still require their request credentials.

| Method | Path | Security | Operation |
|---|---|---|---|
| GET | `/health` | — | Health |
| POST | `/auth/register` | — | Register |
| POST | `/auth/login` | — | Login |
| POST | `/auth/refresh` | — | Refresh |
| GET | `/auth/me` | Bearer | Me |
| POST | `/auth/logout` | Bearer | Logout |
| POST | `/auth/update` | Bearer | Update Account |
| POST | `/auth/avatar` | Bearer | Update Avatar |
| POST | `/offers` | Bearer | Publish |
| GET | `/offers` | Bearer | Active |
| GET | `/offers/mine` | Bearer | Mine |
| GET | `/offers/{offer_id}` | Bearer | Detail |
| POST | `/offers/{offer_id}/requests` | Bearer | Submit |
| GET | `/offers/{offer_id}/requests` | Bearer | For Offer |
| GET | `/import-requests/mine` | Bearer | Mine |
| GET | `/import-requests/received` | Bearer | Received |
| GET | `/import-requests/{request_id}` | Bearer | Detail |
| POST | `/import-requests/{request_id}/cancel` | Bearer | Cancel |
| POST | `/import-requests/{request_id}/accept` | Bearer | Accept |
| POST | `/import-requests/{request_id}/reject` | Bearer | Reject |
| GET | `/notifications/summary` | Bearer | Summary |
| GET | `/notifications` | Bearer | Inbox |
| PATCH | `/notifications/read-all` | Bearer | Read Displayed |
| GET | `/notifications/{notice_id}` | Bearer | Detail |
| DELETE | `/notifications/{notice_id}` | Bearer | Remove |
| PATCH | `/notifications/{notice_id}/read` | Bearer | Read One |
| GET | `/shipments/exports` | Bearer | Exports |
| GET | `/shipments/imports` | Bearer | Imports |
| GET | `/shipments/summary` | Bearer | Summary |
| GET | `/shipments/{shipment_id}` | Bearer | Detail |
| GET | `/shipments/{shipment_id}/events` | Bearer | Events |
| POST | `/shipments/{shipment_id}/dispatch` | Bearer | Dispatch |
| POST | `/shipments/{shipment_id}/cancel` | Bearer | Cancel |
| POST | `/shipments/{shipment_id}/deliver` | Bearer | Deliver |
| POST | `/shipments/{shipment_id}/monitoring/start` | Bearer | Start |
| GET | `/shipments/{shipment_id}/monitoring` | Bearer | Status |
| GET | `/shipments/{shipment_id}/monitoring/readings` | Bearer | Readings |
| GET | `/shipments/{shipment_id}/monitoring/alerts` | Bearer | Alerts |
| GET | `/shipments/{shipment_id}/monitoring/decisions` | Bearer | Decisions |
| GET | `/shipments/{shipment_id}/monitoring/report` | Bearer | Report |
| GET | `/shipments/{shipment_id}/monitoring/frames/{second}` | Bearer | Frame |
