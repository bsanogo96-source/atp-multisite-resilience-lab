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
