#!/usr/bin/env bash
# One-time setup of an Ubuntu Droplet (new, or one already running another project). Run as root:
#   bash setup-server.sh
# Sharing with a project that uses port 80?  HTTP_PORT=8081 bash setup-server.sh
set -euo pipefail

echo "==> Docker"
if ! command -v docker >/dev/null 2>&1; then
  curl -fsSL https://get.docker.com | sh
fi

echo "==> 2 GB swap (building the images needs more than 2 GB RAM for a moment)"
if ! swapon --show | grep -q .; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

echo "==> Firewall"
# Safe on a Droplet that already runs another project: never turn the firewall on
# by itself when other containers are running (it could block their ports).
HTTP_PORT="${HTTP_PORT:-80}"
if ufw status | grep -q "Status: active"; then
  ufw allow OpenSSH
  ufw allow "${HTTP_PORT}/tcp"
  ufw allow 443
  echo "Firewall was already on: allowed SSH, ${HTTP_PORT} and 443."
elif [ -n "$(docker ps -q 2>/dev/null)" ]; then
  echo "Other containers are running: leaving the firewall as it is (off)."
else
  ufw allow OpenSSH
  ufw allow 80/tcp
  ufw allow 443
  ufw --force enable
fi

mkdir -p /opt/natbokh/deploy
if [ ! -f /opt/natbokh/deploy/.env ]; then
  echo
  echo "Next: create /opt/natbokh/deploy/.env (see .env.example), e.g.:"
  echo "  nano /opt/natbokh/deploy/.env"
fi
echo "Done."
