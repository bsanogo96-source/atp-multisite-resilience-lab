# ATP Multisite Resilience Lab

Architecture réseau, sécurité périmétrique, haute disponibilité et plan de continuité/reprise d'activité (**PCA / PRA**) conçus et validés sous **EVE-NG** pour l'infrastructure multi-sites de l'Association of Tennis Professionals (**ATP — `atp.local`**).

---

## 1. Architecture Multi-Sites & Technologies

| Site / Zone | Rôle dans le SI | Composants & Technologies clés | Sous-réseau principal |
| :--- | :--- | :--- | :--- |
| **Londres (Siège UK)** | Cœur de réseau, IAM, Bastion, PCA, SOC | Cluster **pfSense CARP + pfsync**, Samba AD (`DC1`/`DC1Backup`), Bastion VDI XRDP, Nextcloud PCA, Wazuh SIEM, Zabbix | `192.168.10.0/24` à `40.0/24`, `99.0/24` |
| **Datacenter (Cloud)** | Production applicative nominale | Pare-feu `FW-DC-01`, Stack **Docker Compose** (Nextcloud 29 + MariaDB 10.11) | `172.16.10.0/24` |
| **Monaco (Site PRA)** | Reprise d'activité majeure (sinistre Londres) | `PFSENSE-MNC-PRA`, **Tunnel VPN Niveau 2 (TAP)** conservant le plan IP `192.168.10.0/24`, Samba AD `DC3`, Nextcloud PRA | `192.168.10.0/24` (L2) & `192.168.140.0/24` |
| **USA & Australie** | Antennes régionales permanentes | Tunnels VPN **IPsec IKEv2**, contrôleur local `SRV-SAMBA-DC2` (USA) | `192.168.100.0/24`, `192.168.130.0/24`, `192.168.110.0/24` |
| **Nomades (Tournois)** | Accès distant sécurisé des arbitres | **OpenVPN multi-remote** + rebond obligatoire Bastion VDI XRDP (zéro accès direct VLAN 10) | `10.0.8.0/24` |

---

## 2. Indicateurs de Performance Validés (KPIs)

| Indicateur | Exigence initiale | Résultat mesuré (Lab EVE-NG) | Mécanisme technique |
| :--- | :--- | :--- | :--- |
| **RTO Réseau (Londres)** | Haute disponibilité | **`< 15 secondes`** | Bascule automatique pfSense **CARP + pfsync** & OpenVPN `multi-remote` |
| **RTO Applicatif (Nextcloud)** | `48 heures` | **`~1 min 30 s`** | Orchestrateur Bash `demo-pca.sh` (démarrage Docker + restauration SQL + `occ files:scan`) |
| **RPO Données (Nextcloud)** | `36 heures` | **`≤ 15 minutes`** | Tâche `cron` (`pca-sync.sh`) avec verrou `flock`, `mysqldump --single-transaction` et `rsync` |
| **Détection d'intrusion SOC** | Non définie | **`< 5 secondes`** | Corrélation **Wazuh SIEM** (règles personnalisées brute-force XRDP + logs pfSense) |

---

## 3. Structure du Dépôt

```text
atp-multisite-resilience-lab/
├── docs/
│   ├── 01-architecture-plan-ip.md       # Topologie 5 sites, segmentation VLAN et plan d'adressage
│   ├── 02-matrice-flux-pfsense.md       # Aliases pfSense et matrice de filtrage inter-VLAN / VPN
│   ├── 03-cahier-recettes.md            # Scénarios de validation REC-01 à REC-04 et bilan KPIs
│   └── 04-procedure-pra.md              # Runbook opérationnel de bascule PCA (Londres) et PRA (Monaco)
├── docker/
│   └── nextcloud/
│       ├── docker-compose.yml           # Pile applicative Nextcloud + MariaDB
│       └── .env.example                 # Modèle de variables d'environnement (sans secrets)
├── scripts/
│   ├── pca-londres/
│   │   ├── pca-sync.sh                  # Réplication asynchrone cron (15 min) avec verrou flock
│   │   └── demo-pca.sh                  # Orchestrateur de bascule PCA (etat | panne | retour)
│   └── pra-monaco/
│       └── demo-pra.sh                  # Orchestrateur d'activation du site PRA de Monaco
└── security-monitoring/
    ├── wazuh/
    │   └── custom-rules.xml             # Corrélation SIEM : logs pfSense, brute-force XRDP, audit Samba AD & FIM
    └── zabbix/
        └── supervision-items.md         # Métrologie & disponibilité : SNMP pfSense CARP/VPN, Docker & sondes HTTP


# Vérifier l'état du dispositif PCA à Londres (conteneurs, cron, dernier dump SQL)
sudo /usr/local/bin/demo-pca.sh etat

# Déclencher la bascule PCA en cas de perte du Datacenter (gel cron anti-Split-Brain + restauration)
sudo /usr/local/bin/demo-pca.sh panne

# Revenir à l'état nominal une fois le Datacenter rétabli (Failback)
sudo /usr/local/bin/demo-pca.sh retour


---

## Aperçu de l'Architecture & Validations Expérimentales

### Topologie Multi-Sites (Lab EVE-NG)
![Architecture physique multi-sites](docs/assets/01-architecture-physique.png)

### Haute Disponibilité pfSense CARP & Test de Basculement
| État CARP MASTER / BACKUP (Londres) | Test de basculement (Failover) |
| :---: | :---: |
| ![Haute disponibilité CARP](docs/assets/02-ha-carp-pfsense.png) | ![Test de basculement](docs/assets/03-test-basculement-failover.png) |


---

## 5. Perspectives d'Évolution & Réduction des SPOF

Bien que la redondance périmétrique (cluster pfSense CARP) et applicative (PCA Londres / PRA Monaco) soit validée, plusieurs axes d'amélioration sont identifiés pour un passage en production critique :

1. **Élimination des SPOF de commutation (Couche 2)** : les switches uniques présents sur chaque site constituent un point de défaillance unique matériel. La cible consiste à déployer une paire de switches cœur en **Stacking / MLAG** avec agrégation de liens **LACP (IEEE 802.3ad)** vers les pare-feux CARP et teaming NIC côté serveurs.
2. **Remédiation SOC automatisée (Active Response)** : couplage des règles critiques Wazuh (`rule id 100201`) avec l'API/tables d'aliases pfSense pour bannir dynamiquement toute IP source en cas d'attaque par force brute.
3. **Renforcement IAM & Infrastructure as Code** : intégration d'une authentification multi-facteurs (**MFA**) sur l'accès OpenVPN / Bastion VDI et automatisation complète du provisionnement via **Ansible**.


📄 **Dossier complet :** [Consulter le Dossier d'Architecture Technique (PDF)](docs/Dossier-Architecture-Technique-ATP.pdf)

