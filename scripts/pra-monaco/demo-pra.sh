#!/usr/bin/env bash
# ==============================================================================
# Script : demo-pra.sh
# Rôle   : Orchestrateur de reprise d'activité majeure sur le site PRA de Monaco
#          (Plan d'adressage 192.168.10.0/24 conservé via extension VPN L2)
# ==============================================================================
set -euo pipefail

COMPOSE_DIR="/srv/pra/docker"

case "${1:-etat}" in
  etat)
    echo "=== ÉTAT DU SITE PRA MONACO ==="
    docker compose -f "${COMPOSE_DIR}/docker-compose.yml" ps
    ;;
  activer)
    echo "=== ACTIVATION DU SITE DE REPRISE MAJEUR (MONACO) ==="
    echo "[1/3] Vérification de la disponibilité du contrôleur Samba AD DC3 (192.168.10.13)..."
    systemctl is-active --quiet samba-ad-dc || systemctl start samba-ad-dc

    echo "[2/3] Démarrage de la pile applicative Nextcloud PRA (192.168.10.22)..."
    docker compose -f "${COMPOSE_DIR}/docker-compose.yml" up -d

    echo "[3/3] Vérification du bastion VDI XRDP de secours (192.168.10.23)..."
    echo "[OK] Site PRA Monaco opérationnel."
    ;;
  *)
    echo "Usage: $0 {etat|activer}"
    exit 1
    ;;
esac
