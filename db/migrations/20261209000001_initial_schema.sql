-- migrate:up
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Organizations & Users (Section 2 & 3)
CREATE TABLE organizations (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  legal_form          TEXT NOT NULL CHECK (legal_form IN ('TOO', 'IP', 'AO', 'INDIVIDUAL')),
  bin_iin             VARCHAR(12) UNIQUE,
  name                TEXT NOT NULL,
  role_type           TEXT NOT NULL CHECK (role_type IN (
    'direct_shipper', 'vehicle_owner', 'transport_company',
    'freight_forwarder', 'logistics_intermediary', 'shipper_representative',
    'customs_broker', 'insurance_company'
  )),
  verification_status TEXT NOT NULL DEFAULT 'unverified' CHECK (verification_status IN (
    'unverified', 'documents_uploaded', 'under_review',
    'verified', 'update_required', 'suspended', 'rejected'
  )),
  verification_note   TEXT,
  verified_at         TIMESTAMPTZ,
  bank_iban           TEXT,
  bank_bik            TEXT,
  rating_avg          NUMERIC(3,2) NOT NULL DEFAULT 0,
  completed_trips     INTEGER NOT NULL DEFAULT 0,
  pd_consent_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE users (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id     UUID REFERENCES organizations(id),
  full_name           TEXT NOT NULL,
  phone               TEXT UNIQUE NOT NULL,
  email               TEXT UNIQUE,
  phone_verified_at   TIMESTAMPTZ,
  email_verified_at   TIMESTAMPTZ,
  password_hash       TEXT NOT NULL,
  user_role           TEXT NOT NULL CHECK (user_role IN ('owner', 'dispatcher', 'driver', 'admin')),
  notification_prefs  JSONB NOT NULL DEFAULT '{"email":true,"sms":true,"push":true,"telegram":false}',
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. Fleet, Drivers & Availability Calendar (Sections 3.2, 3.3, 13)
CREATE TABLE vehicles (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id     UUID NOT NULL REFERENCES organizations(id),
  vehicle_kind        TEXT NOT NULL CHECK (vehicle_kind IN ('tractor', 'trailer', 'rigid')),
  brand_model         TEXT NOT NULL,
  plate_number        TEXT NOT NULL,
  body_type           TEXT NOT NULL CHECK (body_type IN ('tent', 'reefer', 'isotherm', 'flatbed', 'lowboy', 'container')),
  capacity_tons       NUMERIC(6,2),
  volume_m3           NUMERIC(6,2),
  ownership_basis     TEXT NOT NULL CHECK (ownership_basis IN ('owned', 'leased', 'rented')),
  owner_name          TEXT NOT NULL,
  intl_permits        TEXT[] NOT NULL DEFAULT '{}',
  current_status      TEXT NOT NULL DEFAULT 'free' CHECK (current_status IN (
    'free', 'assigned', 'in_transit', 'loading', 'unloading', 'repair', 'unavailable'
  )),
  verification_status TEXT NOT NULL DEFAULT 'unverified',
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE drivers (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id     UUID NOT NULL REFERENCES organizations(id),
  user_id             UUID REFERENCES users(id),
  full_name           TEXT NOT NULL,
  iin                 VARCHAR(12) NOT NULL,
  phone               TEXT NOT NULL,
  license_number      TEXT NOT NULL,
  license_categories  TEXT[] NOT NULL,
  license_expires_at  DATE NOT NULL,
  passport_expires_at DATE,
  default_vehicle_id  UUID REFERENCES vehicles(id),
  verification_status TEXT NOT NULL DEFAULT 'unverified',
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE vehicle_calendar (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  vehicle_id          UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  status              TEXT NOT NULL,
  starts_at           TIMESTAMPTZ NOT NULL,
  ends_at             TIMESTAMPTZ NOT NULL,
  shipment_id         UUID,
  note                TEXT
);
CREATE INDEX idx_vehicle_calendar_range ON vehicle_calendar (vehicle_id, starts_at, ends_at);

-- 3. Freight Exchange, Free Fleet & Bidding (Sections 4 & 17)
CREATE TABLE cargos (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  code                 TEXT UNIQUE NOT NULL,
  shipper_org_id       UUID NOT NULL REFERENCES organizations(id),
  origin_city          TEXT NOT NULL,
  origin_address       TEXT,
  origin_point         GEOGRAPHY(Point, 4326) NOT NULL,
  destination_city     TEXT NOT NULL,
  destination_address  TEXT,
  destination_point    GEOGRAPHY(Point, 4326) NOT NULL,
  corridor             TEXT NOT NULL,
  load_date            DATE NOT NULL,
  delivery_date        DATE,
  cargo_name           TEXT NOT NULL,
  weight_tons          NUMERIC(7,2) NOT NULL CHECK (weight_tons > 0),
  volume_m3            NUMERIC(7,2),
  places_count         INTEGER,
  body_type            TEXT NOT NULL,
  temp_min_c           NUMERIC(4,1),
  temp_max_c           NUMERIC(4,1),
  price_kzt            BIGINT CHECK (price_kzt IS NULL OR price_kzt >= 0),
  payment_model        TEXT NOT NULL DEFAULT 'SAFE' CHECK (payment_model IN ('SAFE', 'FREE')),
  insurance_requested  BOOLEAN NOT NULL DEFAULT false,
  notes                TEXT,
  status               TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'awarded', 'cancelled', 'expired')),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_cargos_geo_origin ON cargos USING GIST (origin_point);
CREATE INDEX idx_cargos_geo_dest   ON cargos USING GIST (destination_point);
CREATE INDEX idx_cargos_search     ON cargos (status, corridor, body_type, load_date);

CREATE TABLE truck_availabilities (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  vehicle_id           UUID NOT NULL REFERENCES vehicles(id),
  trailer_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  location_city        TEXT NOT NULL,
  location_point       GEOGRAPHY(Point, 4326) NOT NULL,
  desired_directions   TEXT[] NOT NULL DEFAULT '{}',
  available_from       DATE NOT NULL,
  backhaul_ready       BOOLEAN NOT NULL DEFAULT true,
  status               TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'booked', 'expired')),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_trucks_geo ON truck_availabilities USING GIST (location_point);

CREATE TABLE cargo_bids (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  cargo_id             UUID NOT NULL REFERENCES cargos(id) ON DELETE CASCADE,
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  vehicle_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  offered_price_kzt    BIGINT NOT NULL CHECK (offered_price_kzt > 0),
  estimated_days       INTEGER,
  comment              TEXT,
  status               TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected', 'withdrawn')),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 4. Unified Shipment Card, Audit, Chat & Reviews (Sections 10, 11, 16, 20)
CREATE TABLE shipments (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  code                 TEXT UNIQUE NOT NULL,
  cargo_id             UUID REFERENCES cargos(id),
  shipper_org_id       UUID NOT NULL REFERENCES organizations(id),
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  tractor_id           UUID REFERENCES vehicles(id),
  trailer_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  stage                TEXT NOT NULL DEFAULT 'created' CHECK (stage IN (
    'created', 'carrier_found', 'agreed', 'docs_in_progress', 'truck_assigned',
    'arrived_loading', 'loaded', 'departed', 'border_crossing', 'in_transit',
    'arrived_unloading', 'delivered', 'docs_closed', 'paid'
  )),
  payment_model        TEXT NOT NULL CHECK (payment_model IN ('SAFE', 'FREE')),
  agreed_price_kzt     BIGINT NOT NULL CHECK (agreed_price_kzt >= 0),
  platform_fee_kzt     BIGINT NOT NULL DEFAULT 0 CHECK (platform_fee_kzt >= 0),
  carrier_payout_kzt   BIGINT NOT NULL CHECK (carrier_payout_kzt >= 0),
  gps_sharing_enabled  BOOLEAN NOT NULL DEFAULT false,
  last_gps_point       GEOGRAPHY(Point, 4326),
  last_gps_at          TIMESTAMPTZ,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE shipment_audit_log (
  id                   BIGSERIAL PRIMARY KEY,
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  actor_user_id        UUID REFERENCES users(id),
  actor_label          TEXT NOT NULL,
  event_type           TEXT NOT NULL,
  payload              JSONB NOT NULL DEFAULT '{}',
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_audit_shipment ON shipment_audit_log (shipment_id, created_at DESC);

CREATE TABLE shipment_messages (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  sender_user_id       UUID REFERENCES users(id),
  sender_role_label    TEXT NOT NULL,
  message_kind         TEXT NOT NULL DEFAULT 'text' CHECK (message_kind IN ('text', 'voice', 'photo', 'doc', 'gps', 'system')),
  body                 TEXT,
  attachment_doc_id    UUID,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_shipment_messages_ship ON shipment_messages (shipment_id, created_at);

CREATE TABLE shipment_reviews (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  reviewer_org_id      UUID NOT NULL REFERENCES organizations(id),
  target_org_id        UUID NOT NULL REFERENCES organizations(id),
  score                SMALLINT NOT NULL CHECK (score BETWEEN 1 AND 5),
  criteria_scores      JSONB NOT NULL DEFAULT '{}',
  comment              TEXT,
  dispute_status       TEXT NOT NULL DEFAULT 'none' CHECK (dispute_status IN ('none', 'disputed', 'moderated')),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (shipment_id, reviewer_org_id)
);

-- 5. 5-Year Protected Electronic Document Archive (Section 6)
CREATE TABLE documents (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  category             TEXT NOT NULL CHECK (category IN (
    'verification', 'contract', 'transport', 'tax', 'customs', 'border', 'insurance', 'claim'
  )),
  doc_type             TEXT NOT NULL,
  doc_number           TEXT,
  title                TEXT NOT NULL,
  organization_id      UUID REFERENCES organizations(id),
  shipment_id          UUID REFERENCES shipments(id),
  vehicle_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  s3_bucket            TEXT NOT NULL,
  s3_key               TEXT NOT NULL,
  sha256_hex           CHAR(64) NOT NULL,
  mime_type            TEXT NOT NULL,
  size_bytes           BIGINT NOT NULL CHECK (size_bytes >= 0),
  ocr_text             TEXT,
  eds_signed           BOOLEAN NOT NULL DEFAULT false,
  eds_meta             JSONB,
  expires_at           DATE,
  retention_until      DATE NOT NULL,
  legal_hold           BOOLEAN NOT NULL DEFAULT false,
  uploaded_by          UUID REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_docs_expiry   ON documents (expires_at) WHERE expires_at IS NOT NULL;
CREATE INDEX idx_docs_shipment ON documents (shipment_id);
CREATE INDEX idx_docs_org      ON documents (organization_id);
CREATE INDEX idx_docs_fts      ON documents USING GIN (
  to_tsvector('russian', coalesce(title,'') || ' ' || coalesce(doc_number,'') || ' ' || coalesce(ocr_text,''))
);

-- 6. Border (CarGoRuqsat), SAFE Escrow & Transactional Jobs (Sections 7, 12)
CREATE TABLE cargoruqsat_bookings (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  driver_id            UUID NOT NULL REFERENCES drivers(id),
  tractor_id           UUID NOT NULL REFERENCES vehicles(id),
  trailer_id           UUID REFERENCES vehicles(id),
  checkpoint           TEXT NOT NULL,
  slot_at              TIMESTAMPTZ NOT NULL,
  external_ticket_no   TEXT,
  status               TEXT NOT NULL DEFAULT 'prepared' CHECK (status IN ('prepared', 'booked', 'crossed', 'cancelled')),
  ticket_doc_id        UUID REFERENCES documents(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE safe_transactions (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID UNIQUE NOT NULL REFERENCES shipments(id),
  provider_name        TEXT NOT NULL,
  provider_ref         TEXT,
  gross_amount_kzt     BIGINT NOT NULL CHECK (gross_amount_kzt >= 0),
  platform_fee_kzt     BIGINT NOT NULL CHECK (platform_fee_kzt >= 0),
  carrier_payout_kzt   BIGINT NOT NULL CHECK (carrier_payout_kzt >= 0),
  status               TEXT NOT NULL DEFAULT 'pending_deposit' CHECK (status IN (
    'pending_deposit', 'reserved', 'disputed', 'released', 'refunded'
  )),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE jobs (
  id                   BIGSERIAL PRIMARY KEY,
  queue                TEXT NOT NULL DEFAULT 'default',
  job_type             TEXT NOT NULL,
  payload              JSONB NOT NULL DEFAULT '{}',
  status               TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'completed', 'failed', 'dead')),
  attempts             SMALLINT NOT NULL DEFAULT 0,
  max_attempts         SMALLINT NOT NULL DEFAULT 5,
  run_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_error           TEXT,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_jobs_poll ON jobs (queue, run_at) WHERE status = 'pending';

-- 7. Reference Hubs & Checkpoints
CREATE TABLE hubs (
  id          UUID PRIMARY KEY DEFAULT uuidv7(),
  name_ru     TEXT NOT NULL,
  country     CHAR(2) NOT NULL,
  kind        TEXT NOT NULL CHECK (kind IN ('city', 'checkpoint')),
  location    GEOGRAPHY(Point, 4326) NOT NULL,
  UNIQUE (name_ru, country, kind)
);
CREATE INDEX idx_hubs_geo ON hubs USING GIST (location);

-- migrate:down
DROP TABLE IF EXISTS hubs;
DROP TABLE IF EXISTS jobs;
DROP TABLE IF EXISTS safe_transactions;
DROP TABLE IF EXISTS cargoruqsat_bookings;
DROP TABLE IF EXISTS documents;
DROP TABLE IF EXISTS shipment_reviews;
DROP TABLE IF EXISTS shipment_messages;
DROP TABLE IF EXISTS shipment_audit_log;
DROP TABLE IF EXISTS shipments;
DROP TABLE IF EXISTS cargo_bids;
DROP TABLE IF EXISTS truck_availabilities;
DROP TABLE IF EXISTS cargos;
DROP TABLE IF EXISTS vehicle_calendar;
DROP TABLE IF EXISTS drivers;
DROP TABLE IF EXISTS vehicles;
DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS organizations;
