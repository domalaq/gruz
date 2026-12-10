-- migrate:up
-- Stage 3: International Logistics — CarGoRuqsat extensions, Customs Brokers,
-- Permits/Dozvols, Cargo Insurance, GPS Telemetry, and SAFE Escrow workflow.

ALTER TABLE cargoruqsat_bookings
  ADD COLUMN IF NOT EXISTS integration_mode TEXT NOT NULL DEFAULT 'handoff_prefill'
    CHECK (integration_mode IN ('official_api', 'handoff_prefill')),
  ADD COLUMN IF NOT EXISTS handoff_url TEXT,
  ADD COLUMN IF NOT EXISTS chinese_side_notice_ack BOOLEAN NOT NULL DEFAULT true;

ALTER TABLE safe_transactions
  ADD COLUMN IF NOT EXISTS prepayment_kzt BIGINT NOT NULL DEFAULT 0 CHECK (prepayment_kzt >= 0),
  ADD COLUMN IF NOT EXISTS loading_confirmed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS delivery_confirmed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS dispute_reason TEXT;

ALTER TABLE shipments
  ADD COLUMN IF NOT EXISTS gps_share_token TEXT,
  ADD COLUMN IF NOT EXISTS gps_share_expires_at TIMESTAMPTZ;

CREATE TABLE customs_brokers (
  id                UUID PRIMARY KEY DEFAULT uuidv7(),
  company_name      TEXT NOT NULL,
  bin_iin           VARCHAR(12) UNIQUE NOT NULL,
  contact_phone     TEXT NOT NULL,
  email             TEXT,
  checkpoints       TEXT[] NOT NULL DEFAULT '{}',
  corridors         TEXT[] NOT NULL DEFAULT '{}',
  specializations   TEXT[] NOT NULL DEFAULT '{}',
  experience_years  INTEGER NOT NULL DEFAULT 1,
  license_ref       TEXT NOT NULL,
  rating_avg        NUMERIC(3,2) NOT NULL DEFAULT 4.80,
  reviews_count     INTEGER NOT NULL DEFAULT 0,
  base_fee_kzt      BIGINT,
  verified          BOOLEAN NOT NULL DEFAULT true,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE broker_requests (
  id                UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id       UUID NOT NULL REFERENCES shipments(id) ON DELETE CASCADE,
  broker_id         UUID NOT NULL REFERENCES customs_brokers(id),
  requester_org_id  UUID NOT NULL REFERENCES organizations(id),
  corridor          TEXT NOT NULL,
  notes             TEXT,
  status            TEXT NOT NULL DEFAULT 'requested' CHECK (status IN (
    'requested', 'accepted', 'in_progress', 'cleared', 'declined'
  )),
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_broker_requests_ship ON broker_requests (shipment_id, created_at DESC);

CREATE TABLE intl_permits (
  id                UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id   UUID NOT NULL REFERENCES organizations(id),
  shipment_id       UUID REFERENCES shipments(id) ON DELETE SET NULL,
  vehicle_id        UUID REFERENCES vehicles(id) ON DELETE SET NULL,
  permit_kind       TEXT NOT NULL CHECK (permit_kind IN (
    'dozvol_bilateral', 'dozvol_transit', 'oversize_special', 'adr_dangerous', 'tir_carnet', 'cmr_intl'
  )),
  corridor          TEXT NOT NULL,
  permit_number     TEXT NOT NULL,
  issuer            TEXT NOT NULL,
  expires_at        DATE NOT NULL,
  status            TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'used', 'expired', 'requested')),
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_intl_permits_org ON intl_permits (organization_id, expires_at);

CREATE TABLE insurance_policies (
  id                      UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id             UUID NOT NULL REFERENCES shipments(id) ON DELETE CASCADE,
  organization_id         UUID NOT NULL REFERENCES organizations(id),
  insurer_name            TEXT NOT NULL,
  coverage_type           TEXT NOT NULL CHECK (coverage_type IN ('all_risks', 'named_perils')),
  cargo_value_kzt         BIGINT NOT NULL CHECK (cargo_value_kzt > 0),
  premium_kzt             BIGINT NOT NULL CHECK (premium_kzt >= 0),
  status                  TEXT NOT NULL DEFAULT 'quoted' CHECK (status IN (
    'quote_requested', 'quoted', 'payment_pending', 'active_policy', 'declined'
  )),
  policy_number           TEXT,
  policy_doc_id           UUID REFERENCES documents(id),
  valid_until             DATE,
  disclaimer_acknowledged BOOLEAN NOT NULL DEFAULT true,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_insurance_ship ON insurance_policies (shipment_id, created_at DESC);

CREATE TABLE gps_pings (
  id                BIGSERIAL PRIMARY KEY,
  shipment_id       UUID NOT NULL REFERENCES shipments(id) ON DELETE CASCADE,
  point             GEOGRAPHY(Point, 4326) NOT NULL,
  lat               DOUBLE PRECISION NOT NULL,
  lng               DOUBLE PRECISION NOT NULL,
  speed_kmh         DOUBLE PRECISION NOT NULL DEFAULT 0,
  source            TEXT NOT NULL DEFAULT 'driver_app' CHECK (source IN ('driver_app', 'temp_link', 'telematics_api')),
  location_label    TEXT NOT NULL,
  recorded_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_gps_pings_ship ON gps_pings (shipment_id, recorded_at DESC);
CREATE INDEX idx_gps_pings_geo  ON gps_pings USING GIST (point);

-- Seed verified Kazakhstan customs brokers for KZ-CN, KZ-RU, KZ-UZ, and KZ-EU corridors
INSERT INTO customs_brokers (
  company_name, bin_iin, contact_phone, email, checkpoints, corridors,
  specializations, experience_years, license_ref, rating_avg, reviews_count, base_fee_kzt, verified
) VALUES
  (
    'ТОО «Хоргос Брокер Сервис»', '140540018291', '+77273112201', 'broker@khorgos-service.kz',
    ARRAY['ПП «Нур Жолы» — Хоргос', 'ПП «Достык» — Алашанькоу'],
    ARRAY['KZ-CN', 'CN-KZ'],
    ARRAY['Импорт из КНР', 'Транзит ЕАЭС', 'Оформление ДТ и СНТ'],
    11, 'Реестр таможенных представителей КГД МФ РК №0148-Т', 4.92, 84, 85000, true
  ),
  (
    'ТОО «Евразия Таможня Консалт»', '110940004712', '+77172445510', 'ops@eurasia-customs.kz',
    ARRAY['ПП «Жайсан»', 'ПП «Кайрак»', 'ПП «Бахты» — Покиту'],
    ARRAY['KZ-RU', 'RU-KZ', 'KZ-EU'],
    ARRAY['Сборные и промышленные грузы', 'ADR / опасные грузы', 'Негабаритные разрешения'],
    14, 'Реестр таможенных представителей КГД МФ РК №0092-Т', 4.86, 62, 65000, true
  ),
  (
    'ТОО «Шелковый Путь Декларант»', '160340029104', '+77252991140', 'info@silkroad-decl.kz',
    ARRAY['ПП «Жибек Жолы»', 'ПП «Кордай»', 'ПП «Нур Жолы» — Хоргос'],
    ARRAY['KZ-UZ', 'KZ-KG', 'KZ-CN'],
    ARRAY['Скоропортящиеся грузы (рефрижератор)', 'Фитосанитарный и ветконтроль', 'TIR / CMR'],
    9, 'Реестр таможенных представителей КГД МФ РК №0215-Т', 4.89, 51, 55000, true
  )
ON CONFLICT (bin_iin) DO NOTHING;

-- migrate:down
DROP TABLE IF EXISTS gps_pings;
DROP TABLE IF EXISTS insurance_policies;
DROP TABLE IF EXISTS intl_permits;
DROP TABLE IF EXISTS broker_requests;
DROP TABLE IF EXISTS customs_brokers;
ALTER TABLE shipments
  DROP COLUMN IF EXISTS gps_share_expires_at,
  DROP COLUMN IF EXISTS gps_share_token;
ALTER TABLE safe_transactions
  DROP COLUMN IF EXISTS dispute_reason,
  DROP COLUMN IF EXISTS delivery_confirmed_at,
  DROP COLUMN IF EXISTS loading_confirmed_at,
  DROP COLUMN IF EXISTS prepayment_kzt;
ALTER TABLE cargoruqsat_bookings
  DROP COLUMN IF EXISTS chinese_side_notice_ack,
  DROP COLUMN IF EXISTS handoff_url,
  DROP COLUMN IF EXISTS integration_mode;
