.PHONY: infra-up infra-down migrate migrate-down backend-test backend-run frontend-build frontend-dev check

DATABASE_URL ?= postgres://gruz:gruz_dev_password@localhost:5432/gruz_dev?sslmode=disable

infra-up:
	docker compose -f infra/docker-compose.yml up -d

infra-down:
	docker compose -f infra/docker-compose.yml down

migrate:
	DATABASE_URL="$(DATABASE_URL)" dbmate --migrations-dir db/migrations --no-dump-schema up

migrate-down:
	DATABASE_URL="$(DATABASE_URL)" dbmate --migrations-dir db/migrations --no-dump-schema down

backend-test:
	cd backend && gleam test

backend-run:
	cd backend && gleam run

frontend-build:
	npm run build

frontend-dev:
	npm --workspace frontend run dev

mobile-dev:
	npm --workspace mobile run dev

check:
	cd backend && gleam format --check src test && gleam test
	npm run res:build
	npm run test:contracts
	npm --workspace mobile run test
