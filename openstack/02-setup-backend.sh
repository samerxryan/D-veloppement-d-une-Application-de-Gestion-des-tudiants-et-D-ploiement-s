#!/usr/bin/env bash
# ============================================================================
# L3 - OpenStack Backend Instance Setup
# Automated script to be run on the Flask/Gunicorn VM (first boot / cloud-init).
# Do NOT hardcode real private IPs inside the script – use variables.
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# Variables – replace before running or export from the host environment.
# ---------------------------------------------------------------------------
# DB_PRIVATE_IP=192.168.20.31      # PostgreSQL server address
# BACKEND_PRIVATE_IP=192.168.20.21  # This instance's private IP
# FRONTEND_PRIVATE_IP=192.168.20.11  # Frontend instance private IP
# CORS_ORIGINS="http://<FRONTEND_FLOATING_IP>"  # Must match the frontend URL
# ---------------------------------------------------------------------------

echo "==> [1/7] Mise à jour et installation des dépendances système"
apt-get update -y > /dev/null
apt-get install -y python3 python3-venv python3-pip git > /dev/null

echo "==> [2/7] Création de l'environnement virtuel"
# On installe toujours dans /opt/sms/backend
mkdir -p /opt/sms
rm -rf /opt/sms/backend
python3 -m venv /opt/sms/backend/venv
echo "   → venv créé sous /opt/sms/backend/venv"

echo "==> [3/7] Installation des dépendances Python"
/opt/sms/backend/venv/bin/pip install --upgrade pip > /dev/null
/opt/sms/backend/venv/bin/pip install -r /opt/sms/requirements.txt > /dev/null
echo "   → packages installés : $(/opt/sms/backend/venv/bin/pip list --format=columns 2>/dev/null | head -8)"

echo "==> [4/7] Génération du fichier .env"
# On copie le modèle exemple et on remplit les variables d'environnement
cp /opt/sms/backend/.env.vm.example /opt/sms/backend/.env
# Remplacement des placeholders via sed (idempotent)
sed -i "s|^DB_HOST=.*|DB_HOST=${DB_PRIVATE_IP}|" /opt/sms/backend/.env
sed -i "s|^DB_PORT=.*|DB_PORT=5432|" /opt/sms/backend/.env
sed -i "s|^DB_NAME=.*|DB_NAME=students_db|" /opt/sms/backend/.env
sed -i "s|^DB_USER=.*|DB_USER=sms_user|" /opt/sms/backend/.env
sed -i "s|^DB_PASSWORD=.*|DB_PASSWORD=${SMS_USER_PASSWORD}|" /opt/sms/backend/.env
sed -i "s|^FLASK_PORT=.*|FLASK_PORT=5000|" /opt/sms/backend/.env
sed -i "s|^FLASK_DEBUG=.*|FLASK_DEBUG=false|" /opt/sms/backend/.env
sed -i "s|^CORS_ORIGINS=.*|CORS_ORIGINS=${CORS_ORIGINS}|" /opt/sms/backend/.env
chmod 600 /opt/sms/backend/.env
echo "   → .env créé avec DB_HOST=${DB_PRIVATE_IP}, CORS_ORIGINS=${CORS_ORIGINS}"

echo "==> [4/7] Installation du code application"
# On suppose que le code (app.py, db.py, requirements.txt, etc.) a déjà été copié
# depuis l'hôte Windows via le mécanisme de déploiement préalable (scp/pscp).
# Si ce n'est pas le cas, déplacez les fichiers depuis C:\Users\...\StudentMangmentSystem\backend\
if [ ! -f /opt/sms/backend/app.py ]; then
    echo "⚠️  AVERTISSEMENT : /opt/sms/backend/app.py introuvable."
    echo "   Copiez les fichiers backend depuis l'hôte avant de continuer."
fi

echo "==> [5/7] Création du système de service systemd"
cat > /etc/systemd/system/student-api.service << 'SVCEOF'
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
ExecStart=/opt/sms/backend/venv/bin/gunicorn \
    --workers 4 \
    --bind 0.0.0.0:5000 \
    --access-logfile - \
    --error-logfile - \
    app:app
Restart=on-failure
RestartSec=3

[Install]
WantedBy=multi-user.target
SVCEOF
echo "   → service systemd 'student-api.service' créé"

echo "==> [6/7] Activation du service"
systemctl daemon-reload
systemctl enable --now student-api
echo "   → service démarré et activé"

echo "==> [7/7] Vérification santé"
sleep 3
HTTP_CODE=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:5000/api/health)
if [ "$HTTP_CODE" = "200" ]; then
    echo "   ✓ /api/health répond 200 → application opérationnelle"
    curl -s http://127.0.0.1:5000/api/health
else
    echo "✗ /api/health a retourné ${HTTP_CODE} – vérifier les logs :"
    journalctl -u student-api -n 20 --no-pager
fi

echo "==> [OK] Instance Backend prête."
echo "    • API disponible sur http://<BACKEND_PRIVATE_IP>:5000"
echo "    • Santé : /api/health"
echo "    • .env configuré : DB_HOST=${DB_PRIVATE_IP}, DB_PORT=5432"