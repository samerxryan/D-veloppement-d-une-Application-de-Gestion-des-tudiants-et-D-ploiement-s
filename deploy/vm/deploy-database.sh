#!/usr/bin/env bash
# ============================================================================
# Tier 3 - PostgreSQL database VM (192.168.56.30)
# Run as root on the database VM. Expects /tmp/sms-app/{database/init.sql,deploy/...}
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "==> [1/6] Installation de PostgreSQL"
apt-get update -y
apt-get install -y postgresql postgresql-contrib
systemctl enable --now postgresql

PGVER="$(ls /etc/postgresql | sort -V | tail -n1)"
echo "==> PostgreSQL version: ${PGVER}"

echo "==> [2/6] listen_addresses = '*'"
sed -i "s/^#\?listen_addresses.*/listen_addresses = '*'/" \
  "/etc/postgresql/${PGVER}/main/postgresql.conf"

echo "==> [3/6] Autoriser uniquement le backend (192.168.56.20)"
HBA="/etc/postgresql/${PGVER}/main/pg_hba.conf"
if ! grep -q "students_db.*sms_user.*192.168.56.20" "$HBA"; then
  sed -i '1i host    students_db    sms_user    192.168.56.20/32    scram-sha-256' "$HBA"
fi
systemctl restart postgresql

echo "==> [4/6] Rôle + base"
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='sms_user'" | grep -q 1; then
  sudo -u postgres psql -c "CREATE ROLE sms_user LOGIN PASSWORD 'Sms_Db_2026!';"
fi
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='students_db'" | grep -q 1; then
  sudo -u postgres psql -c "CREATE DATABASE students_db OWNER sms_user;"
fi

echo "==> [5/6] Schéma + données (en tant que sms_user)"
PGPASSWORD='Sms_Db_2026!' psql -h 127.0.0.1 -U sms_user -d students_db -f /tmp/sms-app/database/init.sql

echo "==> [6/6] Vérification"
PGPASSWORD='Sms_Db_2026!' psql -h 127.0.0.1 -U sms_user -d students_db \
  -c "SELECT id, registration_number, last_name, first_name, specialty FROM students ORDER BY id;"

echo "==> [OK] Base de données prête."
