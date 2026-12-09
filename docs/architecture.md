# ГРУЗ.КОМ — Архитектура и технический план (Gleam + ReScript + PostgreSQL)

Документ фиксирует выбранный технологический стек, системную архитектуру, схему базы данных PostgreSQL/PostGIS, структуру монорепозитория, границы интеграций для рынка РК и поэтапный план реализации MVP на базе [project-spec.md](./project-spec.md).

---

## 1. Выбранный стек технологий

| Слой | Технология | Обоснование для «Груз.ком» |
| :--- | :--- | :--- |
| **Backend** | **Gleam (BEAM / Erlang OTP)** + `mist` + `wisp` | Строгие алгебраические типы (ADT) для 14 статусов рейса и 7 статусов проверки; нативные WebSockets (чат, GPS, торги); отказоустойчивость OTP. |
| **Database** | **PostgreSQL 18+** *(поддержка 19)* с **PostGIS 3.7** и `pg_trgm` | Встроенный `uuidv7()` (лучшая локальность B-tree индексов), async I/O, геопоиск/обратные загрузки (PostGIS), RU/KZ FTS для 5-летнего архива, строгие ACID-транзакции SAFE. |
| **DB Access** | `pog` + **`squirrel`** | Compile-time проверка всех SQL-запросов напрямую по схеме PostgreSQL без магии ORM. |
| **Background Jobs** | **Postgres `FOR UPDATE SKIP LOCKED` + OTP** *(или `m25` / `mule`)* | Транзакционный outbox (постановка задачи в одной транзакции с изменением рейса), контроль сроков документов, напоминания CarGoRuqsat, рассылки. |
| **Frontend (SPA)** | **ReScript + React (`@rescript/react`) + Vite + Tailwind CSS** | ML-типизация без `null`/`undefined`, единая ментальная модель с Gleam, прямой доступ к экосистеме React (2GIS/Yandex Maps, NCALayer, сложные календари). |
| **SEO-страницы маршрутов** | **SSR на Gleam** (`/routes/kz-ru`, `/routes/kz-cn` и т. д.) | Мгновенная индексация Google/Яндекс для страниц направлений (Раздел 23.4) без усложнения SPA-фронтенда. |
| **Файловый архив (5+ лет)** | **PS Cloud Object Storage (S3, РК)** (`object.pscloud.io` + `archive.pscloud.io`) | Дата-центры в Казахстане, сертификация PCI DSS / ISO 27001, горячий + архивный тиры, защита от удаления через S3-политику без `DeleteObject` + `sha256_hex` в БД. |
| **Генерация PDF** | **Typst CLI** *(альтернатива: Gotenberg/HTML или DOCX)* | Статический Rust-бинарник, рендер кириллических PDF (договоры, заявки, АВР, CMR) за ~20–50 мс без браузерного движка и утечек памяти. |
| **Мобильное приложение** | **React Native + ReScript** (`mobile/` в монорепо) | Переиспользует ReScript-типы, `sury`-схемы и API-клиент из `packages/client-shared/` вместе с вебом; нативный фоновый GPS и камера для водителей. |

---

## 2. Системная архитектура

```mermaid
flowchart TB
  subgraph Clients["Клиенты"]
    WebApp["ReScript + React SPA\n(Заказчик / Перевозчик / Водитель web)"]
    SeoPages["SEO-страницы направлений\n(SSR HTML)"]
    DriverApp["React Native + ReScript\n(Мобильное приложение водителя: GPS + камера)"]
  end

  subgraph Edge["Edge / Proxy (Дата-центр в РК)"]
    Nginx["Reverse Proxy / TLS\n(Caddy / Nginx)"]
  end

  subgraph Core["Backend: Gleam on BEAM (OTP)"]
    HttpApi["Wisp REST API + Auth\n+ SEO SSR Renderer"]
    WsHub["Mist WebSocket Hub\n(Чат рейса, Live GPS, Торги, Уведомления)"]
    Domain["Доменное ядро (ADT)\nБиржа, Автоподбор, Карточка рейса, SAFE"]
    Jobs["OTP Job Workers\n(Контроль сроков, Уведомления, Архив)"]
  end

  subgraph Data["Хранилища данных (резидентство РК)"]
    PG[("PostgreSQL 18 + PostGIS 3.7\n(Основные данные, FTS, Audit, Jobs)")]
    S3[("PS Cloud Object Storage (РК)\nobject.pscloud.io + archive.pscloud.io")]
  end

  subgraph Integrations["Внешние интеграции (изолированные адаптеры)"]
    EDS["ЭЦП: NCALayer (клиент)\n+ SIGEX / Kalkan (проверка)"]
    CRQ["CarGoRuqsat\n(Официальный API / предзаполнение)"]
    Pay["Банк / Платёжный партнёр\n(Модель SAFE Escrow)"]
    Notify["SMS / Email / Telegram / WhatsApp"]
    Pdf["Typst PDF Generator"]
    AI["AI / OCR / Оценка ставок (Этап 4)"]
  end

  WebApp --> Nginx
  SeoPages --> Nginx
  DriverApp --> Nginx
  Nginx --> HttpApi
  Nginx --> WsHub

  HttpApi --> Domain
  WsHub --> Domain
  Domain --> PG
  Domain --> S3
  Jobs --> PG
  Jobs --> Notify
  Jobs --> Pdf
  Domain --> EDS
  Domain --> CRQ
  Domain --> Pay
  Domain --> AI
```

---

## 3. Структура монорепозитория

```text
gruz/
├── docs/
│   ├── project-spec.md          # Концепция и предварительное ТЗ
│   └── architecture.md          # Этот документ
├── prototype/                   # Кликабельный HTML/JS-прототип (GitHub Pages)
├── contracts/
│   ├── openapi.yaml             # Единый контракт REST/JSON между Gleam и ReScript
│   └── fixtures/                # Эталонные JSON-фикстуры для двусторонних CI-тестов
├── db/
│   ├── migrations/              # SQL-миграции (dbmate / goose / psql)
│   └── seeds/                   # Справочники городов, коридоров, КПП РК
├── packages/
│   └── client-shared/           # Общий ReScript-пакет для Web и Mobile (React Native)
│       ├── src/domain/          # Варианты и типы (14 статусов рейса, роли, проверка)
│       ├── src/schemas/         # sury-схемы валидации и сериализации API
│       └── src/api/             # Типизированный HTTP/WebSocket клиент
├── backend/                     # Gleam (BEAM)
│   ├── gleam.toml
│   ├── src/
│   │   ├── gruz.gleam           # Точка входа + OTP Supervisor
│   │   ├── domain/              # Чистые ADT-модели и переходы состояний
│   │   │   ├── verification.gleam
│   │   │   ├── shipment.gleam   # 14-этапный конечный автомат рейса
│   │   │   ├── settlement.gleam # SAFE / FREE расчёт комиссий и статусов
│   │   │   └── matching.gleam   # Скоринг автоподбора и обратных загрузок
│   │   ├── db/
│   │   │   └── sql/             # .sql файлы для squirrel (type-safe codegen)
│   │   ├── web/
│   │   │   ├── router.gleam
│   │   │   ├── handlers/        # REST API обработчики
│   │   │   ├── ws/              # Mist WebSocket комнаты рейсов и уведомлений
│   │   │   └── seo/             # SSR-страницы маршрутов (KZ-RU, KZ-CN и др.)
│   │   ├── jobs/                # OTP-воркеры (контроль сроков, уведомления)
│   │   └── adapters/            # PS Cloud S3, Typst, SMS/Telegram, SIGEX, CarGoRuqsat, SAFE
│   └── test/
├── frontend/                    # Web SPA: ReScript + React + Vite + Tailwind
│   ├── rescript.json
│   ├── package.json
│   ├── src/
│   │   ├── App.res
│   │   ├── bindings/            # Изолированные @module-биндинги (2GIS, NCALayer)
│   │   ├── components/          # UI-система, статус-степпер, бейджи проверки
│   │   └── pages/
│   │       ├── shipper/         # Кабинет заказчика
│   │       ├── carrier/         # Кабинет перевозчика, автопарк, CarGoRuqsat
│   │       ├── driver/          # Адаптивный веб-режим водителя (Этап 1–2)
│   │       └── shipment/        # Единая карточка перевозки (20 разделов)
├── mobile/                      # Driver App: React Native + ReScript (Этап 3)
│   ├── rescript.json
│   ├── package.json
│   └── src/
│       ├── App.res
│       ├── bindings/            # Нативный фоновый GPS, камера CMR, push-уведомления
│       └── screens/             # Рейс, Граница (CarGoRuqsat QR), Чат, Сервисы в пути
└── infra/
    ├── docker-compose.yml       # Локальный Postgres 18 + PostGIS 3.7, MinIO (S3 mock), Mailpit
    └── typst/                   # Шаблоны договоров, заявок, АВР, CMR
```

---

## 4. Типобезопасное доменное моделирование

Ключевая сила пары **Gleam + ReScript** — запрет невалидных состояний на уровне компилятора.

### 4.1. Прозрачные роли участников (Раздел 2.4)
```gleam
pub type OrganizationRole {
  DirectShipper          // Прямой грузовладелец
  VehicleOwner           // Собственник ТС
  TransportCompany       // Транспортная компания
  FreightForwarder       // Экспедитор
  LogisticsIntermediary  // Логистический посредник
  ShipperRepresentative  // Представитель заказчика
  CustomsBroker          // Таможенный брокер
  InsuranceCompany       // Страховая организация
}
```

### 4.2. Статусы проверки и автоконтроль документов (Раздел 3.4–3.5)
```gleam
pub type VerificationStatus {
  Unverified
  DocumentsUploaded
  UnderReview
  Verified                // Проверка платформы «Груз.ком», не госаккредитация
  UpdateRequired(reason: String)
  Suspended(reason: String)
  Rejected(reason: String)
}
```
*Правило домена:* если у водителя, тягача или прицепа истёк обязательный документ (`expires_at < now()`), фоновый воркер переводит сущность в `UpdateRequired`, отправляет уведомление и блокирует выбор этой сущности в формах назначения на рейс и CarGoRuqsat.

### 4.3. 14-этапный автомат перевозки (Раздел 10)
```gleam
pub type ShipmentStage {
  Created
  CarrierFound
  Agreed
  DocsInProgress
  TruckAssigned
  ArrivedLoading
  Loaded
  Departed
  BorderCrossing
  InTransit
  ArrivedUnloading
  Delivered
  DocsClosed
  Paid
}
```
Переходы валидируются функцией `transition(current, next, actor_role, context) -> Result(ShipmentStage, TransitionError)` — например, `Paid` недоступен без подтверждённого `Delivered`, а для внутренних рейсов по РК `BorderCrossing` пропускается.

---

## 5. Схема базы данных (PostgreSQL + PostGIS)

Базовая схема проектируется под Этап 1, но с готовыми таблицами/связями для Этапов 2–4, чтобы избежать болезненных миграций.

### 5.1. Пользователи, организации и проверка (Этап 1)
```sql
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Организации (ТОО / АО / ИП / частные лица)
CREATE TABLE organizations (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  legal_form          TEXT NOT NULL,          -- 'TOO' | 'IP' | 'AO' | 'INDIVIDUAL'
  bin_iin             VARCHAR(12) UNIQUE,     -- БИН юрлица или ИИН ИП/физлица
  name                TEXT NOT NULL,
  role_type           TEXT NOT NULL,          -- DirectShipper, TransportCompany, Forwarder, ...
  verification_status TEXT NOT NULL DEFAULT 'unverified',
  verification_note   TEXT,
  verified_at         TIMESTAMPTZ,
  bank_iban           TEXT,
  bank_bik            TEXT,
  rating_avg          NUMERIC(3,2) NOT NULL DEFAULT 0,
  completed_trips     INTEGER NOT NULL DEFAULT 0,
  pd_consent_at       TIMESTAMPTZ NOT NULL,   -- Согласие на обработку ПДн (Закон РК)
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Учётные записи сотрудников и водителей
CREATE TABLE users (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id     UUID REFERENCES organizations(id),
  full_name           TEXT NOT NULL,
  phone               TEXT UNIQUE NOT NULL,
  email               TEXT UNIQUE,
  phone_verified_at   TIMESTAMPTZ,
  email_verified_at   TIMESTAMPTZ,
  password_hash       TEXT NOT NULL,
  user_role           TEXT NOT NULL,          -- 'owner' | 'dispatcher' | 'driver' | 'admin'
  notification_prefs  JSONB NOT NULL DEFAULT '{}',
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);
```

### 5.2. Автопарк, водители и календарь доступности (Этап 1)
```sql
CREATE TABLE vehicles (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  organization_id     UUID NOT NULL REFERENCES organizations(id),
  vehicle_kind        TEXT NOT NULL,          -- 'tractor' | 'trailer' | 'rigid'
  brand_model         TEXT NOT NULL,
  plate_number        TEXT NOT NULL,
  body_type           TEXT NOT NULL,          -- 'tent' | 'reefer' | 'isotherm' | 'flatbed' | 'lowboy'
  capacity_tons       NUMERIC(6,2),
  volume_m3           NUMERIC(6,2),
  ownership_basis     TEXT NOT NULL,          -- 'owned' | 'leased' | 'rented'
  owner_name          TEXT NOT NULL,
  intl_permits        TEXT[] NOT NULL DEFAULT '{}',
  current_status      TEXT NOT NULL DEFAULT 'free', -- free, assigned, in_transit, loading, unloading, repair, unavailable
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

-- Календарь доступности автопарка (Раздел 13)
CREATE TABLE vehicle_calendar (
  id                  UUID PRIMARY KEY DEFAULT uuidv7(),
  vehicle_id          UUID NOT NULL REFERENCES vehicles(id) ON DELETE CASCADE,
  status              TEXT NOT NULL,          -- free | assigned | in_transit | repair | unavailable
  starts_at           TIMESTAMPTZ NOT NULL,
  ends_at             TIMESTAMPTZ NOT NULL,
  shipment_id         UUID,
  note                TEXT
);
CREATE INDEX idx_vehicle_calendar_range ON vehicle_calendar (vehicle_id, starts_at, ends_at);
```

### 5.3. Биржа грузов, свободного транспорта и торги (Этап 1)
```sql
CREATE TABLE cargos (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  code                 TEXT UNIQUE NOT NULL,  -- CRG-2026-0001
  shipper_org_id       UUID NOT NULL REFERENCES organizations(id),
  origin_city          TEXT NOT NULL,
  origin_address       TEXT,
  origin_point         GEOGRAPHY(Point, 4326) NOT NULL,
  destination_city     TEXT NOT NULL,
  destination_address  TEXT,
  destination_point    GEOGRAPHY(Point, 4326) NOT NULL,
  corridor             TEXT NOT NULL,         -- 'KZ' | 'KZ-RU' | 'RU-KZ' | 'KZ-CN' | 'KZ-UZ' | ...
  load_date            DATE NOT NULL,
  delivery_date        DATE,
  cargo_name           TEXT NOT NULL,
  weight_tons          NUMERIC(7,2) NOT NULL,
  volume_m3            NUMERIC(7,2),
  places_count         INTEGER,
  body_type            TEXT NOT NULL,
  temp_min_c           NUMERIC(4,1),
  temp_max_c           NUMERIC(4,1),
  price_kzt            BIGINT,                -- NULL = договорная / торги
  payment_model        TEXT NOT NULL DEFAULT 'SAFE', -- 'SAFE' | 'FREE'
  insurance_requested  BOOLEAN NOT NULL DEFAULT false,
  notes                TEXT,
  status               TEXT NOT NULL DEFAULT 'open', -- open | awarded | cancelled | expired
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
  status               TEXT NOT NULL DEFAULT 'active',
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_trucks_geo ON truck_availabilities USING GIST (location_point);

CREATE TABLE cargo_bids (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  cargo_id             UUID NOT NULL REFERENCES cargos(id) ON DELETE CASCADE,
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  vehicle_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  offered_price_kzt    BIGINT NOT NULL,
  estimated_days       INTEGER,
  comment              TEXT,
  status               TEXT NOT NULL DEFAULT 'pending', -- pending | accepted | rejected | withdrawn
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
```

### 5.4. Единая карточка перевозки, чат, GPS, рейтинг (Этап 2)
```sql
CREATE TABLE shipments (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  code                 TEXT UNIQUE NOT NULL,  -- GRZ-2026-0842
  cargo_id             UUID REFERENCES cargos(id),
  shipper_org_id       UUID NOT NULL REFERENCES organizations(id),
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  tractor_id           UUID REFERENCES vehicles(id),
  trailer_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  stage                TEXT NOT NULL DEFAULT 'agreed',
  payment_model        TEXT NOT NULL,         -- 'SAFE' | 'FREE'
  agreed_price_kzt     BIGINT NOT NULL,
  platform_fee_kzt     BIGINT NOT NULL DEFAULT 0,
  carrier_payout_kzt   BIGINT NOT NULL,
  gps_sharing_enabled  BOOLEAN NOT NULL DEFAULT false,
  last_gps_point       GEOGRAPHY(Point, 4326),
  last_gps_at          TIMESTAMPTZ,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Неизменяемый журнал действий (Audit Log — только INSERT)
CREATE TABLE shipment_audit_log (
  id                   BIGSERIAL PRIMARY KEY,
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  actor_user_id        UUID REFERENCES users(id),
  actor_label          TEXT NOT NULL,
  event_type           TEXT NOT NULL,
  payload              JSONB NOT NULL DEFAULT '{}',
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Единый чат по каждой перевозке (Раздел 11)
CREATE TABLE shipment_messages (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  sender_user_id       UUID REFERENCES users(id),
  sender_role_label    TEXT NOT NULL,
  message_kind         TEXT NOT NULL DEFAULT 'text', -- text | voice | photo | doc | gps | system
  body                 TEXT,
  attachment_doc_id    UUID,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_shipment_messages_ship ON shipment_messages (shipment_id, created_at);

-- Двусторонний рейтинг (только по подтверждённым сделкам — Раздел 16)
CREATE TABLE shipment_reviews (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  reviewer_org_id      UUID NOT NULL REFERENCES organizations(id),
  target_org_id        UUID NOT NULL REFERENCES organizations(id),
  score                SMALLINT NOT NULL CHECK (score BETWEEN 1 AND 5),
  criteria_scores      JSONB NOT NULL DEFAULT '{}',
  comment              TEXT,
  dispute_status       TEXT NOT NULL DEFAULT 'none', -- none | disputed | moderated
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (shipment_id, reviewer_org_id)
);
```

### 5.5. Пятилетний защищённый архив документов и контроль сроков (Этап 1–2)
```sql
CREATE TABLE documents (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  category             TEXT NOT NULL,         -- verification | contract | transport | tax | customs | border | insurance | claim
  doc_type             TEXT NOT NULL,         -- dogovor | zayavka | cmr | ttn | esf | snt | cargoruqsat | policy | driver_license | ...
  doc_number           TEXT,
  title                TEXT NOT NULL,
  organization_id      UUID REFERENCES organizations(id),
  shipment_id          UUID REFERENCES shipments(id),
  vehicle_id           UUID REFERENCES vehicles(id),
  driver_id            UUID REFERENCES drivers(id),
  s3_key               TEXT NOT NULL,
  sha256_hex           CHAR(64) NOT NULL,     -- Контроль целостности и запрет подмены
  mime_type            TEXT NOT NULL,
  size_bytes           BIGINT NOT NULL,
  ocr_text             TEXT,                  -- Проиндексированный текст для поиска
  eds_signed           BOOLEAN NOT NULL DEFAULT false,
  eds_meta             JSONB,                 -- Данные подписантов и результат проверки ЭЦП
  expires_at           DATE,                  -- Для автоконтроля сроков (Раздел 3.5)
  retention_until      DATE NOT NULL,         -- Минимум +5 лет от даты документа
  legal_hold           BOOLEAN NOT NULL DEFAULT false, -- Блокировка удаления при спорах
  uploaded_by          UUID REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_docs_expiry   ON documents (expires_at) WHERE expires_at IS NOT NULL;
CREATE INDEX idx_docs_shipment ON documents (shipment_id);
CREATE INDEX idx_docs_org      ON documents (organization_id);
CREATE INDEX idx_docs_fts      ON documents USING GIN (
  to_tsvector('russian', coalesce(title,'') || ' ' || coalesce(doc_number,'') || ' ' || coalesce(ocr_text,''))
);
```

### 5.6. CarGoRuqsat, SAFE-расчёты и очередь задач (Этап 2–3)
```sql
CREATE TABLE cargoruqsat_bookings (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID NOT NULL REFERENCES shipments(id),
  carrier_org_id       UUID NOT NULL REFERENCES organizations(id),
  driver_id            UUID NOT NULL REFERENCES drivers(id),
  tractor_id           UUID NOT NULL REFERENCES vehicles(id),
  trailer_id           UUID REFERENCES vehicles(id),
  checkpoint           TEXT NOT NULL,         -- ПП «Нур Жолы», «Достык», ...
  slot_at              TIMESTAMPTZ NOT NULL,
  external_ticket_no   TEXT,
  status               TEXT NOT NULL DEFAULT 'prepared', -- prepared | booked | crossed | cancelled
  ticket_doc_id        UUID REFERENCES documents(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE safe_transactions (
  id                   UUID PRIMARY KEY DEFAULT uuidv7(),
  shipment_id          UUID UNIQUE NOT NULL REFERENCES shipments(id),
  provider_name        TEXT NOT NULL,         -- Подключённый банк / платёжный партнёр
  provider_ref         TEXT,
  gross_amount_kzt     BIGINT NOT NULL,
  platform_fee_kzt     BIGINT NOT NULL,
  carrier_payout_kzt   BIGINT NOT NULL,
  status               TEXT NOT NULL DEFAULT 'pending_deposit', -- pending_deposit | reserved | disputed | released | refunded
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Транзакционная очередь фоновых задач (альтернатива Oban на Postgres)
CREATE TABLE jobs (
  id                   BIGSERIAL PRIMARY KEY,
  queue                TEXT NOT NULL DEFAULT 'default',
  job_type             TEXT NOT NULL,         -- notify_match | check_doc_expiry | render_pdf | send_sms
  payload              JSONB NOT NULL,
  status               TEXT NOT NULL DEFAULT 'pending', -- pending | running | completed | failed | dead
  attempts             SMALLINT NOT NULL DEFAULT 0,
  max_attempts         SMALLINT NOT NULL DEFAULT 5,
  run_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_error           TEXT,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX idx_jobs_poll ON jobs (queue, run_at) WHERE status = 'pending';
```

---

## 6. Контракт между Gleam и ReScript (двусторонний)

Библиотека `sury` работает на стороне ReScript/JS (но теперь переиспользуется сразу между `frontend/` и `mobile/` через `packages/client-shared/`). Чтобы контракт между Gleam-бэкендом и ReScript-клиентами был **двусторонним** и не расходился:

1. **Единый источник правды:** `contracts/openapi.yaml` + набор эталонных JSON-фикстур `contracts/fixtures/*.json` для всех ключевых DTO и enum-значений (14 статусов рейса, 7 статусов проверки, коды ошибок).
2. **Backend (Gleam):** `gleam/json` + `gleam/dynamic/decode` проверяются в `gleam test` на тех же `contracts/fixtures/*.json` (round-trip encode/decode).
3. **Clients (Web + Mobile ReScript):** `packages/client-shared/` валидирует те же `contracts/fixtures/*.json` через `sury` в CI (плюс `sury` умеет экспортировать JSON Schema для сверки с `openapi.yaml`). Любое изменение поля на одной стороне ломает CI до мерджа.
4. **WebSockets (`mist`):** один мультиплексированный сокет на клиента с типизированным протоколом событий (`ChatMessage`, `ShipmentStageChanged`, `BidReceived`, `GpsUpdated`, `NotificationCreated`).

---

## 7. Юридические и интеграционные границы (РК)

1. **Закон РК «О персональных данных и их защите» (Раздел 25.1):**
   * Серверы приложения, PostgreSQL 18 и **PS Cloud Object Storage** (`https://object.pscloud.io` для активных файлов и `https://archive.pscloud.io` для 5-летнего холодного/архивного хранения) размещаются в дата-центрах на территории Республики Казахстан (PCI DSS, ISO/IEC 27001).
   * Для 5-летнего неизменяемого архива используется отдельный S3-ключ приложения **без права `DeleteObject`** (только `PutObject`/`GetObject`) + контроль хэша `sha256_hex` и флаг `legal_hold` в PostgreSQL.
   * Обязательная фиксация согласия пользователя (`pd_consent_at`), шифрование TLS 1.3 + шифрование дисков/бэкапов, ролевой доступ и журнал действий.
2. **Подписание ЭЦП (Раздел 6.2):**
   * На клиенте — изолированный ReScript-модуль `src/bindings/NcaLayer.res` для подписи через локальный NCALayer (`wss://127.0.0.1:13579`) или QR eGov Mobile.
   * На сервере — проверка подписей GOST через официальный сервис (например, SIGEX API или выделенный Kalkan-верификатор). Платформа **никогда не принимает и не хранит ключи и пароли ЭЦП**.
3. **CarGoRuqsat (Раздел 7):**
   * Запрос официального API у оператора; до получения API — режим предзаполнения проверенного пакета данных с безопасным переходом на официальный портал и прикреплением талона к карточке рейса.
4. **Безопасные расчёты SAFE (Раздел 12):**
   * Деньги клиентов не хранятся на операционном счёте «Груз.ком» — используется эскроу/сплит-модель лицензированного банка или платёжного партнёра РК.
5. **Отказ от подмены понятий (Разделы 3.4, 5.3, 9):**
   * Отметка «Проверен» сопровождается пояснением о внутренней проверке платформы; AI-цена маркируется как ориентировочная; отметка «Застраховать груз» не активирует полис до подтверждения и оплаты страховщику.

---

## 8. Поэтапный план реализации (Этап 1 — MVP)

Строгий фокус на Этапе 1 из ТЗ, чтобы выйти к первым заказчикам и перевозчикам за 6–8 недель:

| Спринт | Цель | Основные артефакты |
| :--- | :--- | :--- |
| **Спринт 0 (Неделя 1)** | Каркас и инфраструктура | Монорепозиторий (`backend/` Gleam + `frontend/` ReScript + `infra/` Docker Compose с Postgres/PostGIS и MinIO), CI-проверка компиляции и `squirrel`, первые SQL-миграции. |
| **Спринт 1 (Недели 2–3)** | Авторизация, профили и проверка | Регистрация по телефону/email + БИН/ИИН, прозрачные роли участников, загрузка документов компании/ТС/водителей в S3, админ-модерация статусов проверки + автоконтроль сроков в `jobs`. |
| **Спринт 2 (Недели 4–5)** | Биржа грузов и транспорта | Размещение груза и свободной машины (без повторного ввода из автопарка), быстрый поиск и фильтры, PostGIS-автоподбор + обратные загрузки, календарь автопарка. |
| **Спринт 3 (Неделя 6)** | Торги, уведомления и рейтинг | Отклики и ставки перевозчиков, выбор победителя, WebSocket/Email/Telegram-уведомления, базовый двусторонний рейтинг по подтверждённым сделкам. |
| **Спринт 4 (Недели 7–8)** | Адаптив, SEO-страницы и запуск | Адаптивная мобильная вёрстка (вкл. упрощённый экран водителя), SSR-страницы популярных направлений (`KZ-RU`, `KZ-CN`, `KZ`), продакшн-деплой в ДЦ РК, мониторинг и бэкапы. |

**Следующие этапы без перестройки архитектуры:**
* **Этап 2:** Единая карточка перевозки, Typst-договоры/заявки, NCALayer/SIGEX ЭЦП, 5-летний архив с OCR-поиском, чат рейса, внутренняя CRM.
* **Этап 3:** CarGoRuqsat, каталог брокеров и дозволы, страхование, SAFE-эскроу, нативное приложение водителя с фоновым GPS.
* **Этап 4:** AI-диспетчер (текст/голос/Telegram/WhatsApp), AI-оценка ставок, OCR-сверка документов, корпоративная аналитика, электронная запись на склады и сервисы для водителей.
