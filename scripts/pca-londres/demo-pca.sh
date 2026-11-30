#!/usr/bin/env bash
# ==============================================================================
# Script : demo-pca.sh
# Rôle   : Orchestrateur de bascule PCA et de retour à la normale (Londres)
# Usage  : sudo ./demo-pca.sh {etat|panne|retour}
# ==============================================================================
set -euo pipefail

COMPOSE_DIR="/srv/pca/docker"
LATEST_DUMP="/srv/pca/dumps/latest.sql.gz"
CRON_FILE="/etc/cron.d/atp-pca-sync"
CRON_DISABLED="/etc/cron.d/atp-pca-sync.disabled"

case "${1:-etat}" in
  etat)
    echo "=== ÉTAT DU DISPOSITIF PCA LONDRES ==="
    docker compose -f "${COMPOSE_DIR}/docker-compose.yml" ps
    if [[ -f "$CRON_FILE" ]]; then
      echo "[CRON] Réplication automatique : ACTIVE (toutes les 15 min)"
    else
      echo "[CRON] Réplication automatique : GELÉE (Mode secours actif / Anti-Split-Brain)"
    fi
    ls -lh "$LATEST_DUMP" 2>/dev/null || echo "[WARN] Aucun dump SQL trouvé."
    ;;

  panne)
    echo "=== DÉCLENCHEMENT BASCULE PCA LONDRES ==="
    [[ -f "$LATEST_DUMP" ]] || { echo "[ERREUR] Dump SQL introuvable. Bascule annulée."; exit 1; }

    echo "[1/4] Gel immédiat du cron de réplication (Protection Anti-Split-Brain)..."
    [[ -f "$CRON_FILE" ]] && mv "$CRON_FILE" "$CRON_DISABLED"

    echo "[2/4] Démarrage de la pile Docker Nextcloud + MariaDB de secours..."
    docker compose -f "${COMPOSE_DIR}/docker-compose.yml" up -d
    sleep 8

    echo "[3/4] Restauration de la base de données MariaDB depuis $LATEST_DUMP..."
    gunzip -c "$LATEST_DUMP" | docker exec -i nextcloud-pca-db mysql -u root -p"${MYSQL_ROOT_PASSWORD}" nextcloud

    echo "[4/4] Réindexation des fichiers Nextcloud (occ files:scan)..."
    docker exec -u www-data nextcloud-pca-app php occ files:scan --all

    echo "[OK] Bascule PCA terminée. Penser à mettre à jour l'enregistrement DNS sur Samba AD."
    ;;

  retour)
    echo "=== RETOUR À LA NORMALE (FAILBACK VERS DATACENTER) ==="
    echo "[1/3] Arrêt des conteneurs de secours à Londres..."
    docker compose -f "${COMPOSE_DIR}/docker-compose.yml" down

    echo "[2/3] Réactivation de la tâche cron de réplication..."
    [[ -f "$CRON_DISABLED" ]] && mv "$CRON_DISABLED" "$CRON_FILE"

    echo "[3/3] Lancement d'une synchronisation de vérification..."
    /usr/local/bin/pca-sync.sh
    echo "[OK] Retour à l'état nominal terminé."
    ;;

  *)
    echo "Usage: $0 {etat|panne|retour}"
    exit 1
    ;;
esac
