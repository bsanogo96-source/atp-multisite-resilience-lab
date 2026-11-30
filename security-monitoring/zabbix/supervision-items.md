# Supervision Métrologique & Disponibilité — Zabbix (`192.168.10.16`)

## 1. Réseau & Haute Disponibilité (pfSense CARP)
- **État des interfaces CARP** : vérification SNMP/Agent de l'état `MASTER` sur `PFSENSE-LDN-PRI` et `BACKUP` sur `PFSENSE-LDN-SEC` (alerte immédiate en cas de bascule ou d'état `INIT`).
- **Tunnels VPN IPsec & OpenVPN** : contrôle de disponibilité des passerelles inter-sites (Datacenter, Monaco, USA, Sydney).
- **Latence et perte de paquets WAN** : suivi continu des temps de réponse vers `192.168.176.0/24`.

## 2. Services d'Infrastructure & Identité (`VLAN_10_SRV`)
- **Samba Active Directory (`DC1`, `DC1Backup`, `DC2`, `DC3`)** : disponibilité des ports critiques (`TCP/53`, `TCP/88`, `TCP/389`, `TCP/445`) et synchronisation SYSVOL.
- **Bastion VDI XRDP (`192.168.30.11`)** : supervision du démon `xrdp` (`TCP/3389`), charge CPU/RAM et nombre de sessions actives.

## 3. Plateforme Collaborative & PCA (`Nextcloud`)
- **Sonde HTTP applicative** : vérification du code retour `HTTP 200/302` sur `http://cloud.atp.local:8080`.
- **Conteneurs Docker & MariaDB** : état des conteneurs `nextcloud-app` et `nextcloud-db` et fraîcheur du dernier dump `/srv/pca/dumps/latest.sql.gz` (< 20 minutes).
