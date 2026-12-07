#!/usr/bin/env bash
# ============================================================================
# L3 - OpenStack Frontend Instance Setup
# Automated script to be run on the Nginx VM (first boot / cloud-init).
# Configures Nginx for static hosting AND optional /api reverse proxy to Backend.
# Do NOT hardcode real private IPs inside the script – use variables.
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# Variables – replace before running or export from the host environment.
# ---------------------------------------------------------------------------
# FRONTEND_PRIVATE_IP=192.168.20.11
# BACKEND_PRIVATE_IP=192.168.20.21
# FRONTEND_FLOATING_IP=203.0.113.45   # Public IP for browser access
# API_BASE_URL_MODE="proxy"   # "proxy" ou "direct"
# ---------------------------------------------------------------------------

echo "==> [1/6] Mise à jour et installation de Nginx"
apt-get update -y > /dev/null
apt-get install -y nginx > /dev/null
echo "   → Nginx installé"

echo "==> [2/6] Copie des fichiers du frontend"
# On suppose que le contenu du dossier ./frontend/ (html, css, js) a été
# copié précédemment dans /var/www/sms/ via le mécanisme de déploiement Windows.
mkdir -p /var/www/sms
rm -rf /var/www/sms/*
# Copie récursive – adapter le chemin si les fichiers sont ailleurs
if [ -d /opt/sms/frontend ]; then
    cp -r /opt/sms/frontend/* /var/www/sms/
else
    echo "⚠️  AVERTISSEMENT : /opt/sms/frontend introuvable – copie manuelle requise."
fi
chown -R www-data:www-data /var/www/sms
echo "   → Fichiers statiques copiés dans /var/www/sms/"

echo "==> [3/6] Configuration de js/config.js (API_BASE_URL)"
# Deux modes au choix :
if [ "${API_BASE_URL_MODE}" = "proxy" ]; then
    # Mode proxy : le navigateur appelle /api, Nginx transfère vers le backend
    cat > /var/www/sms/js/config.js << 'EOF'
// Tier 1 – Frontend runtime configuration – calls the API through the Nginx proxy.
window.APP_CONFIG = { API_BASE_URL: "/api" };
EOF
    echo "   → config.js : API_BASE_URL = '/api' (via Nginx proxy)"
else
    # Mode direct : le navigateur appelle directement le backend (CORS requis)
    cat > /var/www/sms/js/config.js << 'EOF'
// Tier 1 – Frontend runtime configuration – direct backend access (CORS required).
window.APP_CONFIG = { API_BASE_URL: "http://${BACKEND_PRIVATE_IP}:5000/api" };
EOF
    echo "   → config.js : API_BASE_URL = 'http://${BACKEND_PRIVATE_IP}:5000/api' (direct, CORS requis)"
fi

echo "==> [4/6] Configuration du site Nginx (static + /api reverse proxy)"
# On copie le modèle de config qui sait être flexible selon la variable $API_BASE_URL_MODE
cp /opt/sms/nginx-student-frontend.conf /etc/nginx/sites-available/sms
# Remplacer les placeholders dans la config Nginx (idempotent)
sed -i "s|{{BACKEND_PRIVATE_IP}}|${BACKEND_PRIVATE_IP}|g" /etc/nginx/sites-available/sms
sed -i "s|{{FRONTEND_FLOATING_IP}}|${FRONTEND_FLOATING_IP}|g" /etc/nginx/sites-available/sms
# Activer le site et désactiver le default
ln -sf /etc/nginx/sites-available/sms /etc/nginx/sites-enabled/sms
rm -f /etc/nginx/sites-enabled/default
echo "   → Site Nginx activé (sms)"

echo "==> [5/6] Test de syntaxie et rechargement"
nginx -t
systemctl reload nginx
echo "   → Nginx reconfiguré et rechargé"

echo "==> [6/6] Vérification"
# Vérification locale
echo "   → Test page locale :"
curl -s -o /dev/null -w "HTTP %{http_code}\n" http://127.0.0.1/

# Vérification santé via proxy (si mode proxy)
if [ "${API_BASE_URL_MODE}" = "proxy" ]; then
    echo "   → Test santé via proxy Nginx :"
    curl -s http://127.0.0.1/api/health
fi

echo "==> [OK] Instance Frontend prête."
echo "    • HTTP accessible sur http://${FRONTEND_FLOATING_IP}/"
echo "    • Mode : ${API_BASE_URL_MODE} (proxy vers ${BACKEND_PRIVATE_IP}:5000)"
echo "    • Fichier de config : /etc/nginx/sites-available/sms"