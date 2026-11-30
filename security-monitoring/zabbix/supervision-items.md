# Supervision Métrologique & Disponibilité — Zabbix (`192.168.10.16`)

## 1. Réseau & Haute Disponibilité (pfSense CARP — SNMPv3)
- **État des interfaces CARP** : contrôle SNMP de l'état `MASTER` sur `PFSENSE-LDN-PRI` et `BACKUP` sur `PFSENSE-LDN-SEC` (alerte immédiate en cas de bascule ou d'état `INIT`).
- **Tunnels VPN IPsec & OpenVPN** : supervision de l'état des passerelles inter-sites (Datacenter, Monaco, USA, Sydney).
- **Latence et perte de paquets WAN** : suivi ICMP continu vers la passerelle de transit `192.168.176.0/24`.

## 2. Santé Système des Serveurs Critiques (`VLAN_10_SRV` & `VLAN_30_ADMIN`)
- **Disponibilité hôtes (Zabbix Agent)** : supervision CPU, mémoire, espace disque et disponibilité ICMP des contrôleurs Samba AD (`DC1`, `DC1Backup`, `DC2`, `DC3`), du serveur Wazuh et du bastion VDI XRDP (`192.168.30.11`).
- **Synchronisation horaire NTP** : contrôle de la dérive d'horloge (`chrony`) indispensable à l'authentification Kerberos et à la corrélation SIEM.

## 3. Plateforme Collaborative & PCA (`Nextcloud`)
- **Sonde Web HTTP** : vérification du code retour `HTTP 200/302` et du temps de réponse sur `http://cloud.atp.local:8080`.
- **Conteneurs Docker & Sauvegardes PCA** : état des conteneurs `nextcloud-app` et `nextcloud-db`, et vérification de l'âge du dernier dump `/srv/pca/dumps/latest.sql.gz` (< 20 minutes).
