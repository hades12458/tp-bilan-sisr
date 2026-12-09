# TP Bilan Intermédiaire SISR — WordPress + Zabbix (Docker)

Petit projet pour le TP bilan intermédiaire. Le but est d'installer une VM Debian
minimaliste, d'y installer Docker avec un script, puis de lancer WordPress et Zabbix
avec `docker compose` en utilisant le mapping de ports.

## Prérequis

- Une VM Debian (ici Debian 12) sur Proxmox, avec un accès réseau et un accès root/sudo
- Docker et docker compose installés (voir plus bas, le script s'en occupe)
- Un navigateur pour accéder aux interfaces web

## Contenu du projet

```
.
├── install_docker.sh      # installe Docker + docker compose
├── docker-compose.yml     # WordPress + Zabbix
└── README.md
```

## Installation

1. Récupérer le projet :

```bash
git clone <url-du-repo>
cd tp-bilan-sisr
```

2. Rendre le script exécutable et le lancer (en root) :

```bash
chmod +x install_docker.sh
sudo ./install_docker.sh
```

Le script ajoute le dépôt officiel Docker et installe `docker-ce` ainsi que
`docker-compose-plugin` (la version la plus récente proposée par le dépôt).

3. Vérifier que tout est là :

```bash
docker --version
docker compose version
```

4. Lancer les conteneurs :

```bash
docker compose up -d
```

Le premier démarrage prend un peu de temps : les images sont téléchargées et
la base de Zabbix importe son schéma automatiquement.

## Accès aux services

| Service        | URL                          | Port |
|----------------|------------------------------|------|
| WordPress      | `http://192.168.20.132:8080` | 8080 |
| Zabbix (web)   | `http://192.168.20.132:8081` | 8081 |
| Zabbix server  | `192.168.20.132:10051`       | 10051 |

- WordPress : terminer l'installation depuis le navigateur (nom du site, compte admin).
- Zabbix : identifiants par défaut `Admin` / `zabbix` (à changer ensuite).

Les ports sont choisis librement côté VM. Ici `8080` pour WordPress et `8081` pour
Zabbix, ce qui évite de toucher au port 80 de la machine.

## Commandes utiles

```bash
docker compose ps                 # état des conteneurs
docker compose logs -f            # voir les logs en direct
docker compose logs -f zabbix-server
docker compose stop               # arrêter
docker compose down               # supprimer les conteneurs (les volumes restent)
```

Pour repartir de zéro (attention, ça efface les données des bases) :

```bash
docker compose down -v
```

## Fonctionnement

- `wordpress-db` et `zabbix-db` sont deux bases MariaDB séparées, une par application,
  pour ne pas mélanger les données.
- `wordpress` et `zabbix-web` ne sont accessibles que via les ports mappés (8080 et 8081).
- Les données sont stockées dans des volumes Docker nommés, donc elles survivent à un
  `docker compose down`.
- `restart: unless-stopped` permet aux conteneurs de remonter au redémarrage de la VM.

## Dépannage

- Les conteneurs redémarrent en boucle au début : c'est souvent le temps que la base
  soit prête. Regarder `docker compose logs`.
- Port déjà utilisé : changer la partie gauche du mapping dans `docker-compose.yml`
  (par exemple `"8080:80"` → `"9080:80"`).
- Accès web impossible : vérifier le pare-feu de la VM et que le port est bien écouté
  (`ss -tuln`).
