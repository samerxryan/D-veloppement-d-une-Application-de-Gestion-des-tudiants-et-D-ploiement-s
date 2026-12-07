#!/usr/bin/env bash
# ============================================================================
# Tier 2 - Flask API backend VM (192.168.56.20)
# Run as root on the backend VM. Expects /tmp/sms-app/{backend,deploy/...}
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "==> [1/6] Paquets Python"
apt-get update -y
apt-get install -y python3 python3-venv python3-pip

echo "==> [2/6] Copie du code vers /opt/sms/backend"
mkdir -p /opt/sms
rm -rf /opt/sms/backend
cp -r /tmp/sms-app/backend /opt/sms/backend
cd /opt/sms/backend

echo "==> [3/6] Environnement virtuel + dépendances"
python3 -m venv venv
./venv/bin/pip install --upgrade pip
./venv/bin/pip install -r requirements.txt

echo "==> [4/6] Configuration .env"
cp /tmp/sms-app/deploy/backend/.env.vm.example /opt/sms/backend/.env
chmod 600 /opt/sms/backend/.env

echo "==> [5/6] Service systemd (Gunicorn)"
cp /tmp/sms-app/deploy/backend/sms-backend.service /etc/systemd/system/sms-backend.service
chown -R www-data:www-data /opt/sms/backend
systemctl daemon-reload
systemctl enable --now sms-backend
sleep 3

echo "==> [6/6] Vérification"
systemctl --no-pager status sms-backend | head -15 || true
echo "--- /api/health ---"
curl -s http://127.0.0.1:5000/api/health || true
echo
echo "==> [OK] Backend prêt."
