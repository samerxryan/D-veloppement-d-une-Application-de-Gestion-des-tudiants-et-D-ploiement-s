#!/usr/bin/env bash
# ============================================================================
# Tier 2 - Flask + Gunicorn backend on the OpenStack backend instance.
# Run as root on backend-inst with:
#   DB_IP=<db fixed IP> bash instance-setup-backend.sh
# Expects the backend code in /tmp/backend (app.py, db.py, requirements.txt).
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

DB_IP="${DB_IP:?Set DB_IP to the database instance fixed IP}"
DB_PASSWORD="${DB_PASSWORD:-Sms_Db_2026!}"
CORS_ORIGINS="${CORS_ORIGINS:-*}"

echo "==> [1/6] apt update + python"
apt-get update -y >/dev/null
apt-get install -y python3 python3-venv python3-pip >/dev/null

echo "==> [2/6] install code + venv"
mkdir -p /opt/sms
rm -rf /opt/sms/backend
mkdir -p /opt/sms/backend
cp -r /tmp/backend/. /opt/sms/backend/
rm -rf /opt/sms/backend/__pycache__
python3 -m venv /opt/sms/backend/venv
/opt/sms/backend/venv/bin/pip install --upgrade pip >/dev/null
/opt/sms/backend/venv/bin/pip install -r /opt/sms/backend/requirements.txt >/dev/null

echo "==> [3/6] .env"
cat > /opt/sms/backend/.env <<EOF
DB_HOST=${DB_IP}
DB_PORT=5432
DB_NAME=students_db
DB_USER=sms_user
DB_PASSWORD=${DB_PASSWORD}
FLASK_PORT=5000
FLASK_DEBUG=false
CORS_ORIGINS=${CORS_ORIGINS}
EOF
chmod 600 /opt/sms/backend/.env

echo "==> [4/6] systemd service"
cat > /etc/systemd/system/student-api.service <<'SVCEOF'
[Unit]
Description=Student Management API (Flask + Gunicorn)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=www-data
Group=www-data
WorkingDirectory=/opt/sms/backend
EnvironmentFile=/opt/sms/backend/.env
ExecStart=/opt/sms/backend/venv/bin/gunicorn --workers 2 --bind 0.0.0.0:5000 --access-logfile - --error-logfile - app:app
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target
SVCEOF

chown -R www-data:www-data /opt/sms/backend

echo "==> [5/6] start"
systemctl daemon-reload
systemctl enable --now student-api >/dev/null
sleep 4

echo "==> [6/6] health"
curl -s -o /dev/null -w "GET /api/health -> HTTP %{http_code}\n" http://127.0.0.1:5000/api/health
curl -s http://127.0.0.1:5000/api/health || true
echo
echo "==> BACKEND READY (DB ${DB_IP}:5432)"
