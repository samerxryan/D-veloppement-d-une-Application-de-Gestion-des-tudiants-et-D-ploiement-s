#!/usr/bin/env bash
# ============================================================================
# Tier 1 - Nginx frontend VM (192.168.56.10)
# Run as root on the frontend VM. Expects /tmp/sms-app/{frontend,deploy/...}
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "==> [1/5] Installation de Nginx"
apt-get update -y
apt-get install -y nginx

echo "==> [2/5] Copie de l'application statique"
mkdir -p /var/www/sms
rm -rf /var/www/sms/*
cp -r /tmp/sms-app/frontend/* /var/www/sms/

echo "==> [3/5] API_BASE_URL = /api (reverse proxy, pas de CORS)"
cat > /var/www/sms/js/config.js <<'EOF'
// Tier 1 runtime configuration - calls the API through the Nginx proxy.
window.APP_CONFIG = { API_BASE_URL: "/api" };
EOF
chown -R www-data:www-data /var/www/sms

echo "==> [4/5] Site Nginx + proxy /api -> backend"
cp /tmp/sms-app/deploy/frontend/sms.conf /etc/nginx/sites-available/sms
ln -sf /etc/nginx/sites-available/sms /etc/nginx/sites-enabled/sms
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl reload nginx

echo "==> [5/5] Vérification"
echo "--- index local ---"
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://127.0.0.1/
echo "--- /api/health via proxy ---"
curl -s http://127.0.0.1/api/health || true
echo
echo "==> [OK] Frontend prêt."
