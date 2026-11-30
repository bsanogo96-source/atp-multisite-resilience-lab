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
3. Procédure de retour à la normale (Failback)
Une fois le Datacenter rétabli et isolé des écritures utilisateurs :
sudo /usr/local/bin/demo-pca.sh retour
samba-tool dns update 127.0.0.1 atp.local cloud A 192.168.10.20 172.16.10.20 -U administrator
4. Bascule PRA majeur sur Monaco (Sinistre total du siège de Londres)
En cas de perte complète du siège de Londres, les serveurs dormants de Monaco (SRV-SAMBA-DC3 en .13, SRV-DOCKER-PRA en .22, SRV-RDP-PRA en .23) exploitent le même plan d'adressage 192.168.10.0/24 via l'extension VPN L2 :
sudo /usr/local/bin/demo-pra.sh activer
2. **Enregistrez le fichier (`Commit`)**
   * Cliquez sur le bouton vert **Commit changes...** en haut à droite[cite: 63].
   * Dans la fenêtre qui s'ouvre, cliquez à nouveau sur **Commit changes** (vérifiez simplement que l'option *Commit directly to the `feature/pca-pra` branch* est cochée).
   * *Vérification :* Vous revenez sur la page du dossier `docs/` et le fichier `04-procedure-pra.md` apparaît dans la liste.

3. **Créez les 3 scripts dans la même branche `feature/pca-pra`**
   Revenez à la racine du dépôt (cliquez sur **atp-multisite-resilience-lab** tout en haut à gauche[cite: 63]), vérifiez que le sélecteur affiche toujours `feature/pca-pra`, puis cliquez sur **Add file → Create new file** pour chacun des trois scripts (en faisant **Commit changes...** après chaque fichier) :
   * `scripts/pca-londres/pca-sync.sh`
   * `scripts/pca-londres/demo-pca.sh`
   * `scripts/pra-monaco/demo-pra.sh`

4. **Fusionnez la branche `feature/pca-pra` dans `develop`**
   * Une fois les 4 fichiers enregistrés, cliquez sur l'onglet **Pull requests** en haut[cite: 63], puis sur **New pull request**.
   * Sélectionnez **base: `develop`** ← **compare: `feature/pca-pra`**.
   * Cliquez sur **Create pull request**, puis sur **Merge pull request** et **Confirm merge**.

Il ne vous restera ensuite plus qu'à répéter cette même mécanique pour les branches `feature/docker-nextcloud` (2 fichiers) et `feature/security-monitoring` (2 fichiers), puis à fusionner `develop` vers `main`.
