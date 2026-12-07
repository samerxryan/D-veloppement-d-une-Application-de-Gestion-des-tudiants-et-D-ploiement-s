#!/usr/bin/env bash
# ============================================================================
# L3 - OpenStack Database Instance Setup
# Automated script to be run on the PostgreSQL VM (first boot / cloud-init).
# Do NOT hardcode real IPs inside the script – use the variables supplied
# by the user or passed as arguments at runtime.
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# Variables – the user must replace these before running, or export them.
# ---------------------------------------------------------------------------
# DB_PRIVATE_IP=192.168.20.31   # Private IP of this DB instance (set by cloud-init)
# ADMIN_PASSWORD=PostgresPass!  # PostgreSQL superuser password (changed after install)
# SMS_USER_PASSWORD=Sms_Db_2026!  # Password for the sms_user role
# ---------------------------------------------------------------------------

echo "==> [1/7] Mise à jour des dépôts"
apt-get update -y > /dev/null

echo "==> [2/7] Installation de PostgreSQL"
apt-get install -y postgresql postgresql-contrib > /dev/null

PGVER="$(ls /etc/postgresql | sort -V | tail -n1)"
echo "   → PostgreSQL ${PGVER} installé"

echo "==> [3/7] Activation de PostgreSQL au démarrage"
systemctl enable --now postgresql

echo "==> [4/7] Configuration de listen_addresses"
# Écouter sur toutes les interfaces privées (nécessaire pour le backend)
sed -i "s/^#\?listen_addresses.*/listen_addresses = '*'/" \
    "/etc/postgresql/${PGVER}/main/postgresql.conf"
echo "   → listen_addresses = '*'"

echo "==> [5/7] Configuration de pg_hba.conf – accès strict depuis le backend"
# Autoriser ONLY le backend à se connecter en scram-sha-256
# Format: host    database    user    CIDR    authentication
PG_HBA_LINE="host    students_db    sms_user    ${DB_PRIVATE_IP}/32    scram-sha-256"

# On s'assure que la ligne n'est pas déjà présente (idempotent)
if ! grep -qF "$PG_HBA_LINE" "/etc/postgresql/${PGVER}/main/pg_hba.conf"; then
    # L'insérer juste après la première ligne 'host' (avant les 'host all all')
    sed -i "/^host/s/^/$PG_HBA_LINE\n/" "/etc/postgresql/${PGVER}/main/pg_hba.conf"
fi
echo "   → pg_hba.conf mis à jour (accès depuis ${DB_PRIVATE_IP}/32 uniquement)"

echo "==> [6/7] Redémarrage de PostgreSQL"
systemctl restart postgresql

echo "==> [7/7] Création de la base de données et du rôle"
# Créer le rôle sms_user (s'il n'existe pas)
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='sms_user'" | grep -q 1; then
    sudo -u postgres psql -c "CREATE ROLE sms_user LOGIN PASSWORD '${SMS_USER_PASSWORD}';"
    echo "   → Rôle sms_user créé"
else
    echo "   → Rôle sms_user existe déjà"
fi

# Créer la base de données students_db (s'il n'existe pas)
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='students_db'" | grep -q 1; then
    sudo -u postgres psql -c "CREATE DATABASE students_db OWNER sms_user;"
    echo "   → Base de données students_db créée"
else
    echo "   → Base de données students_db existe déjà"
fi

# Charger le schéma + données (init.sql)
# On suppose que init.sql se trouve dans /root/ (ou un dossier partagé)
if [ -f /root/database/init.sql ]; then
    PGPASSWORD='${SMS_USER_PASSWORD}' psql -h 127.0.0.1 -U sms_user -d students_db -f /root/database/init.sql
    echo "   → Schéma et données chargés depuis /root/database/init.sql"
else
    echo "⚠️  AVERTISSEMENT : /root/database/init.sql introuvable – saut."
fi

echo "==> [OK] Instance de base de données prête."
echo "    • Base : students_db"
echo "    • Rôle : sms_user (mot de passe défini)"
echo "    • Écoute : * (toutes les interfaces privées)"
echo "    • Accès autorisé : uniquement depuis ${DB_PRIVATE_IP}/32"