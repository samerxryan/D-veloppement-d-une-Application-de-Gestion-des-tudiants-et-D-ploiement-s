#!/usr/bin/env bash
# ============================================================================
# Tier 3 - PostgreSQL setup on the OpenStack database instance.
# Run as root on db-inst with:
#   BACKEND_IP=<backend fixed IP> bash instance-setup-db.sh
# Expects /tmp/init.sql (schema + seed data).
# ============================================================================
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

BACKEND_IP="${BACKEND_IP:?Set BACKEND_IP to the backend instance fixed IP}"
DB_PASSWORD="${DB_PASSWORD:-Sms_Db_2026!}"

echo "==> [1/6] apt update + PostgreSQL"
apt-get update -y >/dev/null
apt-get install -y postgresql postgresql-contrib >/dev/null

PGVER="$(ls /etc/postgresql | sort -V | tail -n1)"
echo "    PostgreSQL ${PGVER} installed"

echo "==> [2/6] listen_addresses = '*'"
sed -i "s/^#\?listen_addresses.*/listen_addresses = '*'/" "/etc/postgresql/${PGVER}/main/postgresql.conf"

echo "==> [3/6] pg_hba: allow only ${BACKEND_IP}/32"
HBA="/etc/postgresql/${PGVER}/main/pg_hba.conf"
LINE="host    students_db    sms_user    ${BACKEND_IP}/32    scram-sha-256"
grep -qF "$LINE" "$HBA" || sed -i "/^host[[:space:]]/i ${LINE}" "$HBA"

echo "==> [4/6] create role + database"
systemctl enable --now postgresql >/dev/null
sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='sms_user'" | grep -q 1 \
  || sudo -u postgres psql -c "CREATE ROLE sms_user LOGIN PASSWORD '${DB_PASSWORD}';"
sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='students_db'" | grep -q 1 \
  || sudo -u postgres psql -c "CREATE DATABASE students_db OWNER sms_user;"
sudo -u postgres psql -c "ALTER ROLE sms_user PASSWORD '${DB_PASSWORD}';" >/dev/null

echo "==> [5/6] restart + load schema"
systemctl restart postgresql
sleep 2
if [ -f /tmp/init.sql ]; then
  PGPASSWORD="$DB_PASSWORD" psql -h 127.0.0.1 -U sms_user -d students_db -f /tmp/init.sql
fi

echo "==> [6/6] verify"
PGPASSWORD="$DB_PASSWORD" psql -h 127.0.0.1 -U sms_user -d students_db -c "SELECT count(*) AS students FROM students;"
ss -lnt | grep 5432 || true
echo "==> DB READY (listen=*, client allowed: ${BACKEND_IP}/32)"
