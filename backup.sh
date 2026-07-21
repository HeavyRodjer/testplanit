#!/bin/bash
set -e

# Get current timestamp (format: YYYYMMDD_HHMMSS)
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_DIR="backup_${TIMESTAMP}"

echo "Creating backup directory: ${BACKUP_DIR}"
mkdir -p "${BACKUP_DIR}"

echo "[1/3] Dumping PostgreSQL database..."
docker compose exec db sh -c "pg_dump -U testplanit_user testplanit_prod > /tmp/backup_db.sql"
docker cp testplanit_db:/tmp/backup_db.sql "${BACKUP_DIR}/backup_db.sql"
docker compose exec db rm /tmp/backup_db.sql

echo "[2/3] Archiving MinIO storage..."
docker cp testplanit_storage:/data "${BACKUP_DIR}/miniodata_temp"
tar -czf "${BACKUP_DIR}/miniodata.tar.gz" -C "${BACKUP_DIR}/miniodata_temp" .
rm -rf "${BACKUP_DIR}/miniodata_temp"

echo "[3/3] Copying configuration files..."
cp .env "${BACKUP_DIR}/.env"
cp docker-compose.yml "${BACKUP_DIR}/docker-compose.yml"

echo ""
echo "======================================================"
echo "Backup successfully completed!"
echo "Backup files are stored in: ${BACKUP_DIR}"
echo "======================================================"
