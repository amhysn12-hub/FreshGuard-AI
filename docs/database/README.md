# PostgreSQL data model

## Entity relationships

Each edge describes one foreign key. A circle indicates optional participation. Uniqueness is derived from unconditional key constraints. A partial index additionally permits at most one accepted request per offer. The service limits a completed simulation to 25 readings.

```mermaid
erDiagram
  currencies ||..o{ countries : "currency_code"
  countries ||..o{ mock_national_registry : "nationality_code"
  countries ||..o{ regions : "country_code"
  mock_national_registry ||..o{ mock_commercial_registry : "owner_registry_id"
  countries ||..o{ mock_commercial_registry : "registration_country"
  mock_national_registry ||..o| users : "national_registry_id"
  users ||..o{ auth_sessions : "user_id"
  mock_commercial_registry ||..o| businesses : "commercial_registry_id"
  users ||..o| businesses : "user_id"
  currencies ||..o{ export_offers : "currency"
  regions ||..o{ export_offers : "departure_from_region"
  regions ||..o{ export_offers : "destination_to_region"
  countries ||..o{ export_offers : "origin"
  products ||..o{ export_offers : "product"
  users ||..o{ export_offers : "seller_id"
  countries ||..o{ import_requests : "buyer_country"
  users ||..o{ import_requests : "buyer_id"
  export_offers ||..o{ import_requests : "offer_id"
  import_requests ||..o| shipments : "request_id_request_status"
  shipments ||..o| monitoring_sessions : "shipment_id"
  users ||..o{ monitoring_sessions : "started_by"
  users |o..o{ shipment_events : "actor_id"
  shipments ||..o{ shipment_events : "shipment_id"
  monitoring_sessions ||..o{ monitoring_readings : "session_id"
  monitoring_sessions ||..o{ monitoring_readings : "session_id_product"
  monitoring_readings ||..o| cooling_decisions : "reading_id"
  monitoring_readings ||..o| cooling_decisions : "reading_id_product"
  monitoring_sessions ||..o{ monitoring_alerts : "session_id"
  monitoring_readings |o..o{ monitoring_alerts : "session_id_reading_id"
  users |o..o{ notifications : "actor_id"
  monitoring_alerts |o..o{ notifications : "monitoring_alert_id"
  users ||..o{ notifications : "recipient_id"
  import_requests ||..o{ notifications : "request_id"
```

## Foreign key map

The diagram shows foreign key direction from child to parent. Each arrow denotes one constraint, including composite keys. The dictionary lists the ORM fields. See [migrations](../../backend/migrations/versions) for check constraints, partial indexes, database permissions and the authoritative schema. The Alembic metadata table is separate.

```mermaid
flowchart BT
  countries -->|currency_code| currencies
  mock_national_registry -->|nationality_code| countries
  regions -->|country_code| countries
  mock_commercial_registry -->|owner_registry_id| mock_national_registry
  mock_commercial_registry -->|registration_country| countries
  users -->|national_registry_id| mock_national_registry
  auth_sessions -->|user_id| users
  businesses -->|commercial_registry_id| mock_commercial_registry
  businesses -->|user_id| users
  export_offers -->|currency| currencies
  export_offers -->|departure, from_region| regions
  export_offers -->|destination, to_region| regions
  export_offers -->|origin| countries
  export_offers -->|product| products
  export_offers -->|seller_id| users
  import_requests -->|buyer_country| countries
  import_requests -->|buyer_id| users
  import_requests -->|offer_id| export_offers
  shipments -->|request_id, request_status| import_requests
  monitoring_sessions -->|shipment_id| shipments
  monitoring_sessions -->|started_by| users
  shipment_events -->|actor_id| users
  shipment_events -->|shipment_id| shipments
  monitoring_readings -->|session_id| monitoring_sessions
  monitoring_readings -->|session_id, product| monitoring_sessions
  cooling_decisions -->|reading_id| monitoring_readings
  cooling_decisions -->|reading_id, product| monitoring_readings
  monitoring_alerts -->|session_id| monitoring_sessions
  monitoring_alerts -->|session_id, reading_id| monitoring_readings
  notifications -->|actor_id| users
  notifications -->|monitoring_alert_id| monitoring_alerts
  notifications -->|recipient_id| users
  notifications -->|request_id| import_requests
```

## currencies

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `code` | VARCHAR(3) | no | PK |
| `name_en` | VARCHAR(100) | no |  |
| `name_ar` | VARCHAR(100) | no |  |
| `position` | SMALLINT | no |  |

## products

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `code` | VARCHAR(32) | no |  |
| `image_key` | VARCHAR(200) | no |  |
| `is_active` | BOOLEAN | no |  |
| `name_en` | VARCHAR(100) | no |  |
| `name_ar` | VARCHAR(100) | no |  |
| `position` | SMALLINT | no |  |

## countries

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `code` | VARCHAR(2) | no | PK |
| `phone_code` | VARCHAR(4) | no |  |
| `currency_code` | VARCHAR(3) | no | currencies.code |
| `name_en` | VARCHAR(100) | no |  |
| `name_ar` | VARCHAR(100) | no |  |
| `position` | SMALLINT | no |  |

## mock_national_registry

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `nationality_code` | VARCHAR(2) | no | countries.code |
| `national_id` | VARCHAR(40) | no |  |
| `first_name` | VARCHAR(120) | no |  |
| `father_name` | VARCHAR(120) | no |  |
| `grandfather_name` | VARCHAR(120) | no |  |
| `family_name` | VARCHAR(120) | no |  |
| `date_of_birth` | DATE | no |  |
| `is_active` | BOOLEAN | no |  |

## regions

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `country_code` | VARCHAR(2) | no | countries.code |
| `name_en` | VARCHAR(100) | no |  |
| `name_ar` | VARCHAR(100) | no |  |
| `position` | SMALLINT | no |  |

## mock_commercial_registry

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `owner_registry_id` | CHAR(32) | no | mock_national_registry.id |
| `registration_country` | VARCHAR(2) | no | countries.code |
| `registration_number` | VARCHAR(100) | no |  |
| `company_name` | VARCHAR(200) | no |  |
| `business_type` | SMALLINT | no |  |
| `city` | VARCHAR(120) | no |  |
| `address` | VARCHAR(300) | no |  |
| `registration_date` | DATE | no |  |
| `expiry_date` | DATE | no |  |
| `status` | VARCHAR(12) | no |  |

## users

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `national_registry_id` | CHAR(32) | no | mock_national_registry.id |
| `contact_city` | VARCHAR(120) | yes |  |
| `contact_address` | VARCHAR(300) | yes |  |
| `avatar` | BLOB | yes |  |
| `email` | VARCHAR(254) | no |  |
| `phone` | VARCHAR(16) | no |  |
| `password_hash` | VARCHAR(255) | no |  |
| `is_active` | BOOLEAN | no |  |
| `created_at` | DATETIME | no |  |

## auth_sessions

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `user_id` | CHAR(32) | no | users.id |
| `access_digest` | VARCHAR(64) | no |  |
| `refresh_digest` | VARCHAR(64) | no |  |
| `created_at` | DATETIME | no |  |
| `access_until` | DATETIME | no |  |
| `expires_at` | DATETIME | no |  |
| `revoked_at` | DATETIME | yes |  |

## businesses

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `user_id` | CHAR(32) | no | users.id |
| `commercial_registry_id` | CHAR(32) | no | mock_commercial_registry.id |
| `created_at` | DATETIME | no |  |

## export_offers

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `number` | BIGINT | no |  |
| `seller_id` | CHAR(32) | no | users.id |
| `publication_key` | CHAR(32) | no |  |
| `seller_name` | VARCHAR(241) | no |  |
| `company` | VARCHAR(200) | no |  |
| `product` | VARCHAR(32) | no | products.code |
| `origin` | VARCHAR(2) | no | countries.code |
| `packing` | VARCHAR(10) | no |  |
| `departure` | VARCHAR(2) | no | regions.country_code |
| `from_region` | VARCHAR(100) | no | regions.name_en |
| `destination` | VARCHAR(2) | no | regions.country_code |
| `to_region` | VARCHAR(100) | no | regions.name_en |
| `ship_date` | DATE | no |  |
| `arrival_date` | DATE | no |  |
| `currency` | VARCHAR(3) | no | currencies.code |
| `quantity_tons` | NUMERIC | no |  |
| `price_per_ton` | NUMERIC | no |  |
| `total_price` | NUMERIC(10, 2) | no |  |
| `published_at` | DATETIME | no |  |
| `expires_at` | DATETIME | no |  |

## import_requests

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `number` | BIGINT | no |  |
| `offer_id` | CHAR(32) | no | export_offers.id |
| `buyer_id` | CHAR(32) | no | users.id |
| `buyer_name` | VARCHAR(483) | no |  |
| `buyer_company` | VARCHAR(200) | no |  |
| `buyer_phone` | VARCHAR(16) | no |  |
| `buyer_country` | VARCHAR(2) | no | countries.code |
| `status` | VARCHAR(12) | no |  |
| `created_at` | DATETIME | no |  |
| `closed_at` | DATETIME | yes |  |
| `close_reason` | VARCHAR(32) | yes |  |

## shipments

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `number` | BIGINT | no |  |
| `request_id` | CHAR(32) | no | import_requests.id |
| `request_status` | VARCHAR(12) | no | import_requests.status |
| `status` | VARCHAR(12) | no |  |
| `created_at` | DATETIME | no |  |
| `updated_at` | DATETIME | no |  |
| `shipped_at` | DATETIME | yes |  |
| `delivered_at` | DATETIME | yes |  |
| `cancelled_at` | DATETIME | yes |  |

## monitoring_sessions

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `shipment_id` | CHAR(32) | no | shipments.id |
| `started_by` | CHAR(32) | no | users.id |
| `scenario` | VARCHAR(20) | no |  |
| `mode` | VARCHAR(12) | no |  |
| `status` | VARCHAR(12) | no |  |
| `duration_seconds` | INTEGER | no |  |
| `simulated_duration_hours` | INTEGER | no |  |
| `created_at` | DATETIME | no |  |
| `started_at` | DATETIME | yes |  |
| `finished_at` | DATETIME | yes |  |
| `last_heartbeat_at` | DATETIME | yes |  |
| `error_code` | VARCHAR(40) | yes |  |
| `model_version` | VARCHAR(64) | no |  |
| `product` | VARCHAR(10) | no |  |

## shipment_events

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `number` | BIGINT | no |  |
| `shipment_id` | CHAR(32) | no | shipments.id |
| `actor_id` | CHAR(32) | yes | users.id |
| `event_type` | VARCHAR(24) | no |  |
| `previous_status` | VARCHAR(12) | yes |  |
| `new_status` | VARCHAR(12) | no |  |
| `created_at` | DATETIME | no |  |

## monitoring_readings

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `session_id` | CHAR(32) | no | monitoring_sessions.id, monitoring_sessions.id |
| `elapsed_seconds` | INTEGER | no |  |
| `simulated_minutes` | INTEGER | no |  |
| `detected_count` | INTEGER | no |  |
| `unripe_count` | INTEGER | yes |  |
| `ripe_count` | INTEGER | yes |  |
| `overripe_count` | INTEGER | yes |  |
| `rotten_count` | INTEGER | yes |  |
| `uncertain_count` | INTEGER | no |  |
| `air_temperature` | FLOAT | yes |  |
| `ripeness_ratio` | FLOAT | yes |  |
| `filtered_ripeness` | FLOAT | yes |  |
| `mean_confidence` | FLOAT | yes |  |
| `quality_status` | VARCHAR(20) | no |  |
| `processing_ms` | FLOAT | no |  |
| `image_key` | VARCHAR(90) | no |  |
| `created_at` | DATETIME | no |  |
| `disease_counts` | JSONB | yes |  |
| `apple_assessment` | JSONB | yes |  |
| `product` | VARCHAR(10) | no | monitoring_sessions.product |
| `science` | JSONB | yes |  |

## cooling_decisions

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `reading_id` | CHAR(32) | no | monitoring_readings.id, monitoring_readings.id |
| `product` | VARCHAR(10) | no | monitoring_readings.product |
| `previous_target` | FLOAT | no |  |
| `new_target` | FLOAT | no |  |
| `reason` | VARCHAR(32) | no |  |
| `changed` | BOOLEAN | no |  |
| `cooling_available` | BOOLEAN | no |  |
| `created_at` | DATETIME | no |  |

## monitoring_alerts

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `session_id` | CHAR(32) | no | monitoring_sessions.id, monitoring_readings.session_id |
| `reading_id` | CHAR(32) | yes | monitoring_readings.id |
| `type` | VARCHAR(32) | no |  |
| `severity` | VARCHAR(12) | no |  |
| `created_at` | DATETIME | no |  |
| `resolved_at` | DATETIME | yes |  |
| `start_second` | INTEGER | no |  |
| `end_second` | INTEGER | yes |  |

## notifications

| Column | Type | Nullable | Keys |
|---|---|---|---|
| `id` | CHAR(32) | no | PK |
| `number` | BIGINT | no |  |
| `recipient_id` | CHAR(32) | no | users.id |
| `actor_id` | CHAR(32) | yes | users.id |
| `request_id` | CHAR(32) | no | import_requests.id |
| `monitoring_alert_id` | CHAR(32) | yes | monitoring_alerts.id |
| `type` | VARCHAR(32) | no |  |
| `created_at` | DATETIME | no |  |
| `read_at` | DATETIME | yes |  |
| `deleted_at` | DATETIME | yes |  |
