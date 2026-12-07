#!/usr/bin/env bash
# ============================================================================
# Tier 1 - Nginx frontend on the OpenStack frontend instance.
# Run as root on frontend-inst with:
#   BACKEND_IP=<backend fixed IP> bash instance-setup-frontend.sh
# Expects the frontend code in /tmp/frontend (index.html, css/, js/).
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

BACKEND_IP="${BACKEND_IP:?Set BACKEND_IP to the backend instance fixed IP}"

echo "==> [1/6] apt update + nginx"
apt-get update -y >/dev/null
apt-get install -y nginx >/dev/null

echo "==> [2/6] static files"
mkdir -p /var/www/sms
rm -rf /var/www/sms/*
cp -r /tmp/frontend/. /var/www/sms/
chown -R www-data:www-data /var/www/sms

echo "==> [3/6] config.js -> /api (Nginx proxy)"
cat > /var/www/sms/js/config.js <<'EOF'
// Tier 1 - OpenStack frontend: the API is reached through the Nginx /api proxy.
window.APP_CONFIG = { API_BASE_URL: "/api" };
EOF
chown www-data:www-data /var/www/sms/js/config.js

echo "==> [4/6] nginx site (static + /api proxy to ${BACKEND_IP}:5000)"
cat > /etc/nginx/sites-available/sms <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    root /var/www/sms;
    index index.html;

    location / {
        try_files \$uri \$uri/ /index.html;
    }

    location /api/ {
        proxy_pass http://${BACKEND_IP}:5000/api/;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }

    add_header X-Content-Type-Options "nosniff" always;
    add_header X-Frame-Options "SAMEORIGIN" always;
}
EOF
ln -sf /etc/nginx/sites-available/sms /etc/nginx/sites-enabled/sms
rm -f /etc/nginx/sites-enabled/default

echo "==> [5/6] nginx -t + reload"
nginx -t
systemctl enable --now nginx >/dev/null
systemctl reload nginx

echo "==> [6/6] verify"
curl -s -o /dev/null -w "GET / -> HTTP %{http_code}\n" http://127.0.0.1/
curl -s -o /dev/null -w "GET /api/health -> HTTP %{http_code}\n" http://127.0.0.1/api/health
curl -s http://127.0.0.1/api/health || true
echo
echo "==> FRONTEND READY (proxy -> ${BACKEND_IP}:5000)"
