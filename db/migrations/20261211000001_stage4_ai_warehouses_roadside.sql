-- migrate:up
-- Stage 4: AI Dispatcher logs, Electronic Warehouse Slot Booking (Section 14),
-- and Driver Roadside Services Catalog with PostGIS coordinates (Section 15).

CREATE TABLE warehouse_slots (
  id              UUID PRIMARY KEY DEFAULT uuidv7(),
  warehouse_name  TEXT NOT NULL,
  city            TEXT NOT NULL,
  dock_gate       TEXT NOT NULL,
  slot_date       DATE NOT NULL,
  time_window     TEXT NOT NULL,
  shipment_code   TEXT,
  organization_id UUID REFERENCES organizations(id),
  status          TEXT NOT NULL DEFAULT 'confirmed' CHECK (status IN ('requested', 'confirmed', 'completed', 'cancelled')),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_warehouse_slots_date ON warehouse_slots (slot_date, warehouse_name);

CREATE TABLE roadside_services (
  id              UUID PRIMARY KEY DEFAULT uuidv7(),
  name            TEXT NOT NULL,
  category        TEXT NOT NULL CHECK (category IN (
    'parking', 'fuel', 'sto', 'tire', 'hotel_shower', 'cafe', 'wash', 'evacuation'
  )),
  corridor        TEXT NOT NULL,
  highway_km      TEXT NOT NULL,
  phone           TEXT NOT NULL,
  open_24h        BOOLEAN NOT NULL DEFAULT true,
  partner_perk    TEXT,
  point           GEOGRAPHY(Point, 4326) NOT NULL,
  lat             DOUBLE PRECISION NOT NULL,
  lng             DOUBLE PRECISION NOT NULL,
  rating_avg      NUMERIC(3,2) NOT NULL DEFAULT 4.70,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_roadside_geo ON roadside_services USING GIST (point);
CREATE INDEX idx_roadside_filter ON roadside_services (category, corridor);

CREATE TABLE ai_dispatch_logs (
  id              UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id UUID REFERENCES organizations(id),
  user_id         UUID REFERENCES users(id),
  action_kind     TEXT NOT NULL CHECK (action_kind IN ('parse_order', 'price_estimate', 'doc_check', 'assistant_qa')),
  prompt_text     TEXT NOT NULL,
  result_json     JSONB NOT NULL DEFAULT '{}',
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Seed Kazakhstan roadside services for drivers along major corridors
INSERT INTO roadside_services (
  name, category, corridor, highway_km, phone, open_24h, partner_perk, point, lat, lng, rating_avg
) VALUES
  (
    'TIR-Стоянка и отель «Хоргос Трак Парк»', 'parking', 'KZ-CN',
    'Трасса Алматы — Хоргос, 298 км (у ПП «Нур Жолы»)', '+77273901122', true,
    'Скидка 15% и бесплатный душ для водителей ГРУЗ.КОМ',
    ST_SetSRID(ST_MakePoint(80.3510, 44.1390), 4326)::geography, 44.1390, 80.3510, 4.88
  ),
  (
    'Грузовое СТО «ТракСервис Алматы» (Volvo / MAN / DAF)', 'sto', 'KZ-RU',
    'БАКАД / Кульджинский тракт, 14 км', '+77019884411', true,
    'Приоритетная компьютерная диагностика без очереди',
    ST_SetSRID(ST_MakePoint(77.0412, 43.3418), 4326)::geography, 43.3418, 77.0412, 4.91
  ),
  (
    'АЗС «Qazaq Oil Truck Hub» + столовая и душ', 'fuel', 'KZ',
    'Трасса М-36 Алматы — Караганда — Астана, 512 км (Балхаш)', '+77103641200', true,
    'Корпоративная топливная карта -4 ₸/л дизеля',
    ST_SetSRID(ST_MakePoint(74.9850, 46.8420), 4326)::geography, 46.8420, 74.9850, 4.76
  ),
  (
    'Шиномонтаж и эвакуация 24/7 «СтепьАссист»', 'evacuation', 'KZ-RU',
    'Трасса Астана — Костанай — граница РФ (ПП «Кайрак»)', '+77052109900', true,
    'Выезд эвакуатора за 40 мин, оплата по безналу',
    ST_SetSRID(ST_MakePoint(64.2100, 53.2140), 4326)::geography, 53.2140, 64.2100, 4.84
  ),
  (
    'Кемпинг, мойка фур и кафе «Жибек Жолы»', 'hotel_shower', 'KZ-UZ',
    'Трасса Шымкент — Ташкент, 98 км (у ПП «Жибек Жолы»)', '+77252778899', true,
    'Бесплатная стоянка на 6 часов при заказе обеда',
    ST_SetSRID(ST_MakePoint(69.3420, 41.4810), 4326)::geography, 41.4810, 69.3420, 4.82
  );

-- migrate:down
DROP TABLE IF EXISTS ai_dispatch_logs;
DROP TABLE IF EXISTS roadside_services;
DROP TABLE IF EXISTS warehouse_slots;
