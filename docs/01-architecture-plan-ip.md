# 01 — Architecture Multi-Sites, Segmentation VLAN et Plan d'Adressage IP

## 1. Topologie globale des cinq environnements

L'infrastructure cible interconnecte cinq environnements autour d'un réseau de transit WAN simulé (`INTERNET-ACCES` — `192.168.176.0/24`) sous **EVE-NG** :

1. **Londres — Siège mondial (UK)** : cœur de réseau redondé autour d'un cluster actif/passif **pfSense CARP + pfsync** (`PFSENSE-LDN-PRI` et `PFSENSE-LDN-SEC`), hébergeant les contrôleurs Active Directory (`atp.local`), le bastion VDI XRDP, le nœud de secours local Nextcloud (PCA), la supervision Zabbix et le SIEM Wazuh.
2. **Datacenter — Cloud (Production applicative)** : protégé par `FW-DC-01` et `SW-DC-01`, hébergeant l'instance nominale de production **Nextcloud** (`SRV-DC-DOCKER-APP` — `172.16.10.20/24`).
3. **Monaco — France (Site PRA majeur)** : protégé par `PFSENSE-MNC-PRA` et `SW-MNC-CORE`. Les serveurs dormants (`SRV-SAMBA-DC3`, `SRV-DOCKER-PRA`, `SRV-RDP-PRA`) partagent le même plan d'adressage `192.168.10.0/24` que Londres via un **tunnel VPN de niveau 2 (TAP)** afin d'éviter toute reconfiguration IP lors d'un sinistre majeur.
4. **Ponte-Vedra Beach (USA) & Sydney (Australie)** : antennes régionales interconnectées par tunnels VPN IPsec IKEv2 (`PFSENSE-USA-01` avec contrôleur local `SRV-SAMBA-DC2`, et `PFSENSE-SYD-01`).
5. **Nomades (Tournois ATP)** : accès distant sécurisé via **OpenVPN multi-remote** (pool `10.0.8.0/24`) avec rebond obligatoire vers le bastion VDI XRDP.

---

## 2. Segmentation réseau (VLAN) du siège de Londres

| VLAN ID | Nom de l'interface | Sous-réseau | Passerelle VIP (CARP) | Rôle & Niveau de confiance |
| :---: | :--- | :--- | :--- | :--- |
| **VLAN 10** | `VLAN_10_SRV` | `192.168.10.0/24` | `192.168.10.254` | Zone serveurs critiques (AD/DNS, SIEM Wazuh, Zabbix, Nextcloud PCA) — **Accès nomade direct interdit** |
| **VLAN 20** | `VLAN_20_DMZ` | `192.168.20.0/24` | `192.168.20.254` | Zone démilitarisée (Reverse Proxy TLS `SRV-HAPROXY-DMZ-UB`) |
| **VLAN 30** | `VLAN_30_ADMIN` | `192.168.30.0/24` | `192.168.30.254` | Zone d'administration et Bastion VDI XRDP (`SRV-RDP-ADMIN-DB`) |
| **VLAN 40** | `VLAN_40_CLIENTS` | `192.168.40.0/24` | `192.168.40.254` | Réseau bureautique des collaborateurs fixes de Londres |
| **VLAN 99** | `VLAN_99_MGMT` | `192.168.99.0/24` | `192.168.99.254` | Réseau d'administration hors-bande (WebUI pfSense, SSH, consoles d'admin) |

---

## 3. Plan d'adressage IP détaillé

| Site / Zone | Équipement | Rôle fonctionnel | VLAN / Interface | Adresse IP / Masque |
| :--- | :--- | :--- | :--- | :--- |
| **Londres (Siège)** | `PFSENSE-LDN-PRI` | Pare-feu primaire HA (MASTER CARP) | WAN / Multi-VLAN | `192.168.176.10` / VIP `.3` |
| **Londres (Siège)** | `PFSENSE-LDN-SEC` | Pare-feu secondaire HA (BACKUP CARP) | WAN / Multi-VLAN | `192.168.176.11` / VIP `.3` |
| **Londres (Siège)** | `SRV-SAMBA-DC1-DB` | Contrôleur de domaine principal AD / DNS | `VLAN_10_SRV` | `192.168.10.10/24` |
| **Londres (Siège)** | `SRV-SAMBA-DC1Backup-DB` | Contrôleur de domaine secondaire AD / DNS | `VLAN_10_SRV` | `192.168.10.11/24` |
| **Londres (Siège)** | `SRV-WAZUH-SIEM` | Serveur SIEM (Manager, Indexer, Dashboard) | `VLAN_10_SRV` | `192.168.10.15/24` |
| **Londres (Siège)** | `SRV-ZABBIX-ITSM-DB` | Serveur de supervision et d'alerting | `VLAN_10_SRV` | `192.168.10.16/24` |
| **Londres (Siège)** | `SRV-DOCKER-LDN-UB` | Serveur Nextcloud de secours local (PCA) | `VLAN_10_SRV` | `192.168.10.20/24` |
| **Londres (Siège)** | `SRV-HAPROXY-DMZ-UB` | Reverse proxy / terminaison TLS en DMZ | `VLAN_20_DMZ` | `192.168.20.10/24` |
| **Londres (Siège)** | `USER-UBU-ADMIN` | Poste d'administration interne | `VLAN_30_ADMIN` | `192.168.30.10/24` |
| **Londres (Siège)** | `SRV-RDP-ADMIN-DB` | Bastion de bureaux virtuels XRDP (nomades) | `VLAN_30_ADMIN` | `192.168.30.11/24` |
| **Datacenter Cloud** | `SRV-DC-DOCKER-APP` | Instance principale Nextcloud (Docker Compose) | `VLAN 10 Cloud` | `172.16.10.20/24` |
| **Monaco (PRA)** | `SRV-SAMBA-DC3` | Contrôleur de domaine AD / DNS de secours | `Extension L2` | `192.168.10.13/24` |
| **Monaco (PRA)** | `SRV-DOCKER-PRA` | Instance Nextcloud dormante (PRA) | `Extension L2` | `192.168.10.22/24` |
| **Monaco (PRA)** | `SRV-RDP-PRA` | Bastion VDI XRDP de secours (PRA) | `Extension L2` | `192.168.10.23/24` |
| **Monaco (PRA)** | `USER-UBU-LAN` | Poste client témoin de validation Monaco | `LAN Monaco` | `192.168.140.10/24` |
| **USA (Floride)** | `SRV-SAMBA-DC2` | Contrôleur de domaine AD / DNS local USA | `LAN USA` | `192.168.100.10/24` |
| **USA (Floride)** | `USER-USA-USER1` | Poste utilisateur régional USA | `LAN USA` | `192.168.130.10/24` |
| **Australie (Sydney)** | `CLI-SYD-USER1` | Poste utilisateur régional Sydney | `LAN Sydney` | `192.168.110.10/24` |
| **Nomades (WAN)** | `Nomade-01` | Client externe via tunnel OpenVPN | `tun0 (Pool VPN)` | `10.0.8.0/24` |
