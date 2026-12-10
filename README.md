# ГРУЗ.КОМ — Цифровая логистическая платформа

Концепция, предварительное ТЗ, архитектура и **Этап 1 MVP** цифровой логистической платформы «Груз.ком» (**Gleam on BEAM + ReScript 12 + PostgreSQL 18 / PostGIS 3.7 + PS Cloud S3**).

**Онлайн-прототип (GitHub Pages):** https://domalaq.github.io/gruz/

## Структура монорепозитория

- [docs/project-spec.md](./docs/project-spec.md) — концепция развития и предварительное ТЗ.
- [docs/architecture.md](./docs/architecture.md) — архитектура, схема БД и план реализации.
- [backend/](./backend/) — Gleam (BEAM) сервер: `wisp` + `mist` (REST, WebSockets `/ws`, SSR SEO-страницы `/routes/*`), `pog` PostgreSQL 18 + PostGIS 3.7 репозиторий, OTP pub/sub, SMS/WhatsApp OTP-авторизация и отзываемые сессии.
- [packages/client-shared/](./packages/client-shared/) — общий ReScript-пакет доменных типов и `sury`-схем для Web и Mobile.
- [frontend/](./frontend/) — Web SPA на ReScript 12 + React 19 + Vite (включая упрощённый мобильный режим водителя).
- [mobile/](./mobile/) — каркас мобильного приложения водителя (React Native + ReScript).
- [contracts/](./contracts/) — OpenAPI 3.1 контракт и 12 эталонных JSON-фикстур (двусторонние CI-тесты Gleam + ReScript).
- [db/](./db/) — `dbmate` миграции PostgreSQL 18 + PostGIS 3.7 и справочник городов/КПП Казахстана.
- [infra/](./infra/) — `Dockerfile`, `Caddyfile` (TLS 1.3), `docker-compose.prod.yml` и скрипт бэкапа БД в PS Cloud S3 (`archive.pscloud.io`).
- [prototype/](./prototype/) — интерактивный кликабельный прототип для демонстрации.

## Локальный запуск (Этап 1 MVP)

```bash
# 1. Применить миграции PostgreSQL 18 + PostGIS 3.7
make migrate

# 2. Проверить весь стек (Gleam format+tests, ReScript workspaces, 12 контрактных тестов)
make check

# 3. Запустить Gleam backend (http://localhost:4000)
set -a && source .env && set +a && make backend-run

# 4. Запустить ReScript + Vite frontend (http://localhost:5173)
make frontend-dev
```

## Продакшн-деплой (дата-центр в РК)

```bash
docker compose -f infra/docker-compose.prod.yml up -d --build
```
Ежедневное резервное копирование PostgreSQL в PS Cloud S3 (`https://archive.pscloud.io`): `infra/scripts/backup-pg-to-pscloud.sh`.
