# 02 — Matrice de Filtrage pfSense, Aliases et Interconnexions VPN

## 1. Principes de sécurité périmétrique

- **Default Deny (blocage implicite)** : tout flux inter-VLAN ou entrant qui n'est pas explicitement autorisé est bloqué et journalisé vers **Wazuh SIEM** (`192.168.10.15:514/UDP`).
- **Factorisation par Aliases** : toutes les règles s'appuient sur des objets logiques (`NET_VLAN_*`, `SRV_*`, `PORTS_*`) pour faciliter l'audit et la maintenance.
- **Zéro exposition directe du VLAN 10** : les utilisateurs nomades connectés via OpenVPN sont strictement confinés au rebond RDP (`TCP/3389`) vers le bastion VDI en VLAN 30.

---

## 2. Aliases structurants configurés sur pfSense

| Nom de l'Alias | Type | Valeurs associées | Rôle fonctionnel |
| :--- | :--- | :--- | :--- |
| `NET_VLAN_SRV` | Network | `192.168.10.0/24` | Réseau des serveurs critiques (AD, SIEM, Zabbix, PCA) |
| `NET_VLAN_DMZ` | Network | `192.168.20.0/24` | Zone démilitarisée (Reverse Proxy TLS) |
| `NET_VLAN_ADMIN` | Network | `192.168.30.0/24` | Zone d'administration et Bastion VDI XRDP |
| `NET_VLAN_CLIENTS` | Network | `192.168.40.0/24` | Réseau bureautique des collaborateurs Londres |
| `NET_VLAN_MGMT` | Network | `192.168.99.0/24` | Réseau d'administration hors-bande |
| `SRV_AD_DNS` | Host(s) | `192.168.10.10`, `192.168.10.11` | Contrôleurs de domaine Samba AD (`atp.local`) |
| `SRV_SIEM_SUPERVISION` | Host(s) | `192.168.10.15`, `192.168.10.16` | Serveurs Wazuh SIEM et Zabbix |
| `SRV_BASTION_VDI` | Host(s) | `192.168.30.11` | Bastion de bureaux virtuels XRDP pour nomades |
| `PORTS_AD_CORE` | Port(s) | `53, 88, 123, 135, 389, 445, 464, 636, 3268` | Ports requis pour Active Directory, Kerberos, DNS et NTP |

---

## 3. Matrice synthétique des flux autorisés (Londres)

| Interface | Source | Destination | Ports / Protocole | Action | Justification métier & sécurité |
| :--- | :--- | :--- | :--- | :---: | :--- |
| **WAN** | `Any` | `WAN VIP (.3)` | `UDP/1194` | PASS | Terminaison des tunnels OpenVPN nomades (tournois) |
| **WAN** | `Pairs IPsec` | `WAN VIP (.3)` | `UDP/500, UDP/4500, ESP` | PASS | Établissement des tunnels VPN site-à-site IKEv2 |
| **WAN** | `Any` | `WAN VIP (.3)` | `CARP (Proto 112)` | PASS | Négociation haute disponibilité entre nœuds PRI et SEC |
| **SYNC** | `SYNC net` | `SYNC net` | `Any (pfsync)` | PASS | Synchronisation temps réel des états de pare-feu |
| **OpenVPN** | `10.0.8.0/24` | `SRV_BASTION_VDI` (`192.168.30.11`) | `TCP/3389` | PASS | Accès unique des arbitres nomades au bastion VDI |
| **OpenVPN** | `10.0.8.0/24` | `NET_VLAN_SRV` (`192.168.10.0/24`) | `Any` | **BLOCK** | **Isolation stricte : zéro accès direct au réseau serveur** |
| **VLAN_30_ADMIN** | `SRV_BASTION_VDI` | `SRV_AD_DNS` | `PORTS_AD_CORE` | PASS | Authentification Kerberos/SSSD des sessions XRDP |
| **VLAN_30_ADMIN** | `SRV_BASTION_VDI` | `172.16.10.20` / `192.168.10.20` | `TCP/80, TCP/443, TCP/8080` | PASS | Accès collaboratif Nextcloud depuis le bureau virtuel |
| **VLAN_40_CLIENTS** | `NET_VLAN_CLIENTS` | `SRV_AD_DNS` | `PORTS_AD_CORE` | PASS | Ouverture de session domaine et résolution DNS interne |
| **VLAN_99_MGMT** | `NET_VLAN_MGMT` | `Any` | `TCP/22, TCP/443, ICMP` | PASS | Administration dédiée des équipements et serveurs |
