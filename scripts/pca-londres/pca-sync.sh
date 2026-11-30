#!/usr/bin/env bash
# ==============================================================================
# Script : pca-sync.sh
# Rôle   : Réplication asynchrone Nextcloud (MariaDB + Data) depuis le Datacenter
#          vers le nœud de secours PCA de Londres (Exécution cron toutes les 15 min)
# ==============================================================================
set -euo pipefail

LOCK_FILE="/var/lock/atp-pca-sync.lock"
REMOTE_HOST="172.16.10.20"
REMOTE_USER="pca-sync"
BACKUP_DIR="/srv/pca/dumps"
DATA_DEST="/srv/pca/nextcloud_data"
RETENTION_DAYS=7
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[WARN] $(date -Is) - Une synchronisation PCA est déjà en cours. Abandon."
  exit 1
fi

mkdir -p "$BACKUP_DIR" "$DATA_DEST"

echo "[INFO] $(date -Is) - Début du dump transactionnel MariaDB depuis $REMOTE_HOST..."
ssh -o BatchMode=yes -o ConnectTimeout=10 "${REMOTE_USER}@${REMOTE_HOST}" \
  "docker exec nextcloud-db mysqldump --single-transaction --quick --lock-tables=false -u root -p\"\${MYSQL_ROOT_PASSWORD}\" nextcloud" \
  | gzip > "${BACKUP_DIR}/nextcloud_${TIMESTAMP}.sql.gz"

ln -sf "${BACKUP_DIR}/nextcloud_${TIMESTAMP}.sql.gz" "${BACKUP_DIR}/latest.sql.gz"

echo "[INFO] $(date -Is) - Synchronisation différentielle des fichiers Nextcloud..."
rsync -az --delete "${REMOTE_USER}@${REMOTE_HOST}:/srv/docker/nextcloud/data/" "${DATA_DEST}/"

echo "[INFO] $(date -Is) - Purge des dumps de plus de ${RETENTION_DAYS} jours..."
find "$BACKUP_DIR" -name "nextcloud_*.sql.gz" -type f -mtime +${RETENTION_DAYS} -delete

echo "[OK] $(date -Is) - Synchronisation PCA terminée avec succès."
