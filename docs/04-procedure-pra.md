# 04 — Runbook Opérationnel : Continuité (PCA) et Reprise d'Activité (PRA)

## 1. Architecture de réplication asynchrone (RPO ≤ 15 min)

- **Source nominale** : `SRV-DC-DOCKER-APP` (`172.16.10.20` — Datacenter Cloud).
- **Cible PCA (Londres)** : `SRV-DOCKER-LDN-UB` (`192.168.10.20` — conteneurs dormants à l'arrêt en régime nominal).
- **Cible PRA (Monaco)** : `SRV-DOCKER-PRA` (`192.168.10.22` — extension VPN niveau 2).
- **Mécanisme** : tâche `cron` toutes les 15 minutes exécutant `/usr/local/bin/pca-sync.sh` en mode *pull* via SSH avec verrou exclusif `flock`, dump cohérent `mysqldump --single-transaction` (rétention glissante de 7 jours) et synchronisation différentielle `rsync -a --delete` des fichiers utilisateurs.

---

## 2. Procédure de bascule PCA sur Londres (Incident Datacenter)

1. **Confirmation de l'incident** : réception de l'alerte critique Zabbix sur `SRV-DC-DOCKER-APP` et levée de doute par l'administrateur d'astreinte.
2. **Validation** : accord formel du Responsable Infrastructure / DSI (pas de bascule automatique aveugle afin d'éviter tout faux positif).
3. **Exécution de l'orchestrateur PCA** sur `SRV-DOCKER-LDN-UB` :
   ```bash
   sudo /usr/local/bin/demo-pca.sh panne

Ce script vérifie l'intégrité du dernier dump SQL, désactive immédiatement la tâche cron (protection anti-Split-Brain), démarre les conteneurs MariaDB et Nextcloud locaux, restaure la base et réindexe les fichiers via occ files:scan --all.


4. Bascule de la résolution DNS interne sur SRV-SAMBA-DC1-DB :
samba-tool dns update 127.0.0.1 atp.local cloud A 172.16.10.20 192.168.10.20 -U administrator


## 3. Procédure de retour à la normale (Failback)
Une fois le Datacenter rétabli et isolé des écritures utilisateurs :
sudo /usr/local/bin/demo-pca.sh retour
samba-tool dns update 127.0.0.1 atp.local cloud A 192.168.10.20 172.16.10.20 -U administrator



## 4. Bascule PRA majeur sur Monaco (Sinistre total du siège de Londres)
En cas de perte complète du siège de Londres, les serveurs dormants de Monaco (SRV-SAMBA-DC3 en .13, SRV-DOCKER-PRA en .22, SRV-RDP-PRA en .23) exploitent le même plan d'adressage 192.168.10.0/24 via l'extension VPN L2 :
sudo /usr/local/bin/demo-pra.sh activer
#### 2. `scripts/pca-londres/pca-sync.sh`

```bash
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
