# TP Bilan Intermédiaire SISR — WordPress + Zabbix (Docker)

## Sommaire

- [Objectif](#objectif)
- [Environnement](#environnement)
- [Installation de Docker](#installation-de-docker)
- [Docker Compose](#docker-compose)
- [Lancement et accès](#lancement-et-accès)
- [Tests et vérifications](#tests-et-vérifications)
- [Problèmes rencontrés](#problèmes-rencontrés)
- [Conclusion](#conclusion)

## Objectif

- Installer une VM minimaliste sur Proxmox (Debian).
- Fournir un script `install_docker.sh` qui installe Docker et docker-compose.
- Installer **WordPress** et **Zabbix** avec Docker en utilisant le mapping de ports.
- Pousser le projet sur un dépôt GitHub.

## Environnement

**VM (Proxmox)**

| Élément | Valeur |
|---|---|
| OS | Debian GNU/Linux 12 (bookworm) |
| Architecture | x86_64 |
| IP | 192.168.20.132 |
| RAM | ~1,9 Go (+ swap 1 Go) |
| Disque | 19 Go |

**Conteneurs** (projet dans `/opt/tp-bilan-sisr`)

| Service | Image | Port(s) |
|---|---|---|
| `wordpress-db` | mariadb:11 | interne 3306 |
| `wordpress` | wordpress:latest | `8080:80` |
| `zabbix-db` | mariadb:11 | interne 3306 |
| `zabbix-server` | zabbix/zabbix-server-mysql:alpine-7.0-latest | `10051:10051` |
| `zabbix-web` | zabbix/zabbix-web-nginx-mysql:alpine-7.0-latest | `8081:8080` |

Deux bases séparées (une par application). Seuls les ports utiles sont exposés : 8080 (WordPress), 8081 (Zabbix web), 10051 (Zabbix server/agents).

## Installation de Docker

Script `install_docker.sh` (dépôt officiel Docker) :

```bash
#!/bin/bash
# install docker + docker-compose (Debian 12)
set -e

[ "$(id -u)" -eq 0 ] || { echo "à lancer en root : sudo ./install_docker.sh"; exit 1; }

apt-get update
apt-get install -y ca-certificates curl
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# alias docker-compose (le plugin s'installe comme "docker compose")
ln -sf /usr/libexec/docker/cli-plugins/docker-compose /usr/local/bin/docker-compose

systemctl enable --now docker

docker -v
docker-compose -v
```

Versions installées :

- `Docker version 29.10.1`
- `Docker Compose version v5.8.1`

### Points à noter

| Ligne / élément | Rôle |
|---|---|
| `set -e` | Stoppe le script à la première erreur (évite une install incomplète). |
| `[ "$(id -u)" -eq 0 ] ...` | Vérifie qu'on est root (`id -u` = 0). |
| `install -m 0755 -d /etc/apt/keyrings` | Crée le dossier des clés de dépôts avec les bons droits. |
| `$(dpkg --print-architecture)` | Récupère l'archi (`amd64`, etc.) automatiquement. |
| `$(. /etc/os-release && echo "$VERSION_CODENAME")` | Récupère le nom de code de la distro (`bookworm`) pour cibler le bon dépôt. |
| `systemctl enable --now docker` | Active Docker au démarrage et le lance immédiatement. |

- **Clé GPG + `signed-by`** : APT vérifie l'authenticité des paquets. `signed-by=...docker.asc` limite cette clé au dépôt Docker uniquement.
- **`docker-compose` vs `docker compose`** : le paquet `docker-compose-plugin` fournit `docker compose` (espace). Le `ln -sf` crée la commande `docker-compose` (tiret) attendue par le TP.

## Docker Compose

Fichier `docker-compose.yml` :

```yaml
# WordPress + Zabbix

services:

  wordpress-db:
    image: mariadb:11
    restart: unless-stopped
    environment:
      MARIADB_DATABASE: wordpress
      MARIADB_USER: wp
      MARIADB_PASSWORD: wp_password
      MARIADB_ROOT_PASSWORD: root_password
    volumes:
      - wordpress-db:/var/lib/mysql

  wordpress:
    image: wordpress:latest
    restart: unless-stopped
    depends_on:
      - wordpress-db
    ports:
      - "8080:80"
    environment:
      WORDPRESS_DB_HOST: wordpress-db:3306
      WORDPRESS_DB_NAME: wordpress
      WORDPRESS_DB_USER: wp
      WORDPRESS_DB_PASSWORD: wp_password
    volumes:
      - wordpress-data:/var/www/html

  zabbix-db:
    image: mariadb:11
    restart: unless-stopped
    environment:
      MARIADB_DATABASE: zabbix
      MARIADB_USER: zabbix
      MARIADB_PASSWORD: zabbix_password
      MARIADB_ROOT_PASSWORD: root_password
    volumes:
      - zabbix-db:/var/lib/mysql

  zabbix-server:
    image: zabbix/zabbix-server-mysql:alpine-7.0-latest
    restart: unless-stopped
    depends_on:
      - zabbix-db
    ports:
      - "10051:10051"
    environment:
      DB_SERVER_HOST: zabbix-db
      MYSQL_DATABASE: zabbix
      MYSQL_USER: zabbix
      MYSQL_PASSWORD: zabbix_password
      MYSQL_ROOT_PASSWORD: root_password

  zabbix-web:
    image: zabbix/zabbix-web-nginx-mysql:alpine-7.0-latest
    restart: unless-stopped
    depends_on:
      - zabbix-db
      - zabbix-server
    ports:
      - "8081:8080"
    environment:
      ZBX_SERVER_HOST: zabbix-server
      DB_SERVER_HOST: zabbix-db
      MYSQL_DATABASE: zabbix
      MYSQL_USER: zabbix
      MYSQL_PASSWORD: zabbix_password
      PHP_TZ: Europe/Paris

volumes:
  wordpress-db:
  wordpress-data:
  zabbix-db:
```

Points importants :
- Une base MariaDB par application (données séparées).
- `depends_on` pour l'ordre de démarrage.
- Volumes nommés pour la persistance (`docker-compose down` ne les supprime pas).
- `restart: unless-stopped` pour redémarrer les services au boot.

## Lancement et accès

```bash
git clone https://github.com/hades12458/tp-bilan-sisr.git
cd tp-bilan-sisr
chmod +x install_docker.sh
sudo ./install_docker.sh

docker-compose up -d
```

| Service | URL | Identifiants |
|---|---|---|
| WordPress | http://192.168.20.132:8080 | à créer au 1er accès |
| Zabbix (web) | http://192.168.20.132:8081 | `Admin` / `zabbix` |
| Zabbix server | `192.168.20.132:10051` | (agents) |

## Tests et vérifications

État des conteneurs :

```text
NAME            STATUS
wordpress       Up   0.0.0.0:8080->80/tcp
wordpress-db    Up
zabbix-db       Up
zabbix-server   Up   0.0.0.0:10051->10051/tcp
zabbix-web      Up (healthy)   0.0.0.0:8081->8080/tcp
```

Vérifications :

- `docker -v` / `docker-compose -v` : versions affichées correctement.
- WordPress : `curl -I http://192.168.20.132:8080` → `302` (redirection vers l'installation).
- Zabbix web : `curl -I http://192.168.20.132:8081` → `200`.
- Zabbix server : `docker compose exec zabbix-web curl -s http://localhost:8080/ping` → `{"response":"pong"}`.
- Base Zabbix : 203 tables importées.

## Problèmes rencontrés

| Problème | Cause | Solution |
|---|---|---|
| SSH root refusé (`Permission denied`) | `PermitRootLogin without-password` sur Debian | Ajout de `/etc/ssh/sshd_config.d/00-enable-root.conf` (`PermitRootLogin yes`) puis `reload ssh` |
| `docker-compose` absent alors que `docker compose` marche | Le plugin compose installe seulement la commande avec espace | `ln -sf /usr/libexec/docker/cli-plugins/docker-compose /usr/local/bin/docker-compose` |
| Zabbix met un peu de temps au 1er démarrage | Import du schéma SQL dans MariaDB | Attendre, vérifier avec `docker-compose logs -f zabbix-server` |

## Conclusion

TP fonctionnel sur la VM Debian 12 : Docker et docker-compose installés par script, WordPress accessible sur le port 8080 et Zabbix (serveur + web) sur 10051/8081, avec un seul `docker-compose.yml` et des volumes persistants.
