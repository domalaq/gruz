#!/usr/bin/env bash
# Daily automated PostgreSQL backup to PS Cloud Object Storage (Kazakhstan)
# Satisfies Spec Sections 25.1 & 25.4 (data residency in KZ + automated disaster recovery).

set -euo pipefail

: "${DATABASE_URL:?DATABASE_URL is required}"
: "${S3_ARCHIVE_ENDPOINT:=https://archive.pscloud.io}"
: "${S3_BACKUP_BUCKET:=gruz-db-backups}"

TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_FILE="/tmp/gruz_pg_${TIMESTAMP}.sql.gz"

echo "[backup] Dumping PostgreSQL database..."
pg_dump "${DATABASE_URL}" --format=plain --no-owner --no-acl | gzip -9 > "${BACKUP_FILE}"

echo "[backup] Uploading ${BACKUP_FILE} to PS Cloud S3 (${S3_ARCHIVE_ENDPOINT}/${S3_BACKUP_BUCKET})..."
aws --endpoint-url "${S3_ARCHIVE_ENDPOINT}" s3 cp \
  "${BACKUP_FILE}" \
  "s3://${S3_BACKUP_BUCKET}/daily/gruz_pg_${TIMESTAMP}.sql.gz"

rm -f "${BACKUP_FILE}"
echo "[backup] Completed successfully at ${TIMESTAMP}."
