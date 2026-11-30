# 03 — Cahier de Recettes & Indicateurs de Performance (KPIs)

L'ensemble de l'architecture cible a été validé expérimentalement sous **EVE-NG** à travers quatre scénarios de recette couvrant la sécurité d'accès, la haute disponibilité réseau, la continuité applicative et la détection SOC.

## 1. Synthèse des résultats de validation

| ID Test | Scénario testé | Protocole de test exécuté | Objectif cible (SLA) | Résultat mesuré | Statut |
| :--- | :--- | :--- | :--- | :--- | :---: |
| **REC-01** | **Accès nomade sécurisé** | Connexion OpenVPN depuis `Nomade-01`, authentification LDAP `atp.local`, rebond XRDP vers `SRV-RDP-ADMIN-DB` et blocage ping/SSH direct vers `VLAN_10_SRV`. | `0 %` d'exposition directe du VLAN 10 | Flux filtré exclusivement vers `TCP/3389` (Bastion VDI) ; accès direct VLAN 10 bloqué et journalisé. | ✅ VALIDÉ |
| **REC-02** | **Haute disponibilité CARP** | Coupure brutale de l'interface WAN du pare-feu primaire `PFSENSE-LDN-PRI` pendant un flux continu et une session OpenVPN active. | RTO réseau `< 15 s` sans perte de session | Bascule immédiate de `PFSENSE-LDN-SEC` en état **MASTER** ; reconnexion `multi-remote` transparente. | ✅ VALIDÉ |
| **REC-03** | **Continuité Nextcloud (PCA)** | Arrêt de `SRV-DC-DOCKER-APP` (Datacenter), exécution de `demo-pca.sh panne`, bascule DNS `samba-tool`, test d'accès depuis le VDI, puis `demo-pca.sh retour`. | RTO `< 15 min` / RPO `≤ 15 min` | Reprise applicative complète en **`~1 min 30 s`**, zéro perte de données (`RPO ≤ 15 min`), gel `cron` anti-Split-Brain actif. | ✅ VALIDÉ |
| **REC-04** | **Détection SOC & SIEM** | Simulation de tentatives de force brute XRDP depuis un client nomade VPN (`10.0.8.2`) et corrélation dans le tableau de bord Wazuh SIEM. | Détection `< 5 s` avec traçabilité IP | Alerte générée en quasi temps réel avec corrélation entre l'IP VPN source (`10.0.8.2`) et le bastion cible. | ✅ VALIDÉ |

## 2. Comparaison avec les exigences contractuelles ATP

| Indicateur | Exigence initiale ATP | Performance mesurée sur maquette | Gain obtenu |
| :--- | :--- | :--- | :--- |
| **RTO Réseau (Londres)** | Haute disponibilité sans coupure | **`< 15 secondes`** (CARP + pfsync) | Conforme |
| **RTO Applicatif (Nextcloud)** | `48 heures` (PRA classique) | **`~1 minute 30 secondes`** (PCA scripté) | **Facteur > 1 900x** |
| **RPO Données (Nextcloud)** | `36 heures` | **`≤ 15 minutes`** (cron `rsync` + `mysqldump`) | **Facteur 144x** |
| **Détection d'intrusion SOC** | Non définie initialement | **`< 5 secondes`** (Wazuh SIEM) | Couverture temps réel |
