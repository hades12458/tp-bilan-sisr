#!/bin/bash
# Installe Docker + docker compose sur Debian (testé sur Debian 12 bookworm)
# A lancer en root : sudo ./install_docker.sh

set -e

# On vérifie qu'on est bien root
if [ "$(id -u)" -ne 0 ]; then
  echo "Il faut lancer le script en root (sudo ./install_docker.sh)"
  exit 1
fi

# Dépendances pour ajouter le dépôt Docker
apt-get update
apt-get install -y ca-certificates curl gnupg

# Clé GPG officielle de Docker
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

# Ajout du dépôt Docker stable (la version suit la distro)
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update

# Docker + le plugin compose (docker compose v2, version la plus récente dispo)
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Démarrage du service et activation au démarrage
systemctl enable --now docker

echo
echo "C'est installé :"
docker --version
docker compose version
