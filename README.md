# ГРУЗ.КОМ — Цифровая логистическая платформа

Концепция, предварительное ТЗ и интерактивный кликабельный прототип цифровой логистической платформы «Груз.ком».

## Структура проекта

- [docs/project-spec.md](./docs/project-spec.md) — концепция развития и предварительное техническое задание.
- [docs/architecture.md](./docs/architecture.md) — архитектура (Gleam + ReScript + PostgreSQL/PostGIS), схема БД и план реализации MVP.
- [prototype/](./prototype/) — интерактивный веб-прототип (роли: Заказчик, Перевозчик, Водитель, Единая карточка перевозки, AI-диспетчер, CarGoRuqsat, SAFE/FREE).

**Онлайн-прототип:** https://domalaq.github.io/gruz/

## Локальный запуск прототипа

```bash
python3 -m http.server 8123 --directory prototype
```

Откройте http://localhost:8123 в браузере.
