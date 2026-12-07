#!/bin/bash
# ============================================================================
# Deploy the 3-tier SMS application onto the OpenStack instances.
# Run on the OpenStack controller as user "sms" (needs ~/.ssh/sms_key).
#
#   bash deploy-app-on-instances.sh
#
# Expects:
#   /home/sms/app/backend   (app.py, db.py, requirements.txt)
#   /home/sms/app/frontend  (index.html, css/, js/)
#   /home/sms/app/init.sql
#   /home/sms/instance-setup-{db,backend,frontend}.sh
# ============================================================================
set -e
source /opt/stack/devstack/openrc admin admin
KEY="$HOME/.ssh/sms_key"
SSH="ssh -i $KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=15 -o BatchMode=yes"
SCP="scp -i $KEY -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o BatchMode=yes"

echo "=== 0. Controller network plumbing (br-ex + NAT for instance internet) ==="
sudo ip addr add 172.24.4.1/24 dev br-ex 2>/dev/null || true
sudo ip link set br-ex up
sudo sysctl -w net.ipv4.ip_forward=1 >/dev/null
sudo iptables -C POSTROUTING -s 172.24.4.0/24 -o enp0s3 -j MASQUERADE 2>/dev/null || \
  sudo iptables -t nat -A POSTROUTING -s 172.24.4.0/24 -o enp0s3 -j MASQUERADE
sudo iptables -C FORWARD -i br-ex -o enp0s3 -j ACCEPT 2>/dev/null || \
  sudo iptables -I FORWARD -i br-ex -o enp0s3 -j ACCEPT
sudo iptables -C FORWARD -i enp0s3 -o br-ex -j ACCEPT 2>/dev/null || \
  sudo iptables -I FORWARD -i enp0s3 -o br-ex -j ACCEPT

server_ip() { openstack server show "$1" -f value -c addresses | grep -oE "$2" | head -1; }

DB_FIXED=$(server_ip db-inst '192\.168\.100\.[0-9]+')
BE_FIXED=$(server_ip backend-inst '192\.168\.100\.[0-9]+')
FE_FIXED=$(server_ip frontend-inst '192\.168\.100\.[0-9]+')
DB_FIP=$(server_ip db-inst '172\.24\.4\.[0-9]+')
BE_FIP=$(server_ip backend-inst '172\.24\.4\.[0-9]+')
FE_FIP=$(server_ip frontend-inst '172\.24\.4\.[0-9]+')
echo "db=$DB_FIXED ($DB_FIP)  backend=$BE_FIXED ($BE_FIP)  frontend=$FE_FIXED ($FE_FIP)"

echo "=== 1. Wait for SSH on the 3 instances ==="
for fip in "$DB_FIP" "$BE_FIP" "$FE_FIP"; do
  for i in $(seq 1 60); do
    if nc -z -w 3 "$fip" 22 2>/dev/null; then echo "$fip: ssh up"; break; fi
    sleep 10
  done
done

echo "=== 2. Copy code + setup scripts ==="
$SCP /home/sms/instance-setup-db.sh "ubuntu@$DB_FIP:/tmp/" >/dev/null
$SCP /home/sms/app/init.sql "ubuntu@$DB_FIP:/tmp/" >/dev/null
$SCP -r /home/sms/app/backend "ubuntu@$BE_FIP:/tmp/" >/dev/null
$SCP /home/sms/instance-setup-backend.sh "ubuntu@$BE_FIP:/tmp/" >/dev/null
$SCP -r /home/sms/app/frontend "ubuntu@$FE_FIP:/tmp/" >/dev/null
$SCP /home/sms/instance-setup-frontend.sh "ubuntu@$FE_FIP:/tmp/" >/dev/null
echo "copied"

echo "=== 3. Database tier ==="
$SSH "ubuntu@$DB_FIP" "sudo BACKEND_IP=$BE_FIXED bash /tmp/instance-setup-db.sh"

echo "=== 4. Backend tier ==="
$SSH "ubuntu@$BE_FIP" "sudo DB_IP=$DB_FIXED CORS_ORIGINS='*' bash /tmp/instance-setup-backend.sh"

echo "=== 5. Frontend tier ==="
$SSH "ubuntu@$FE_FIP" "sudo BACKEND_IP=$BE_FIXED bash /tmp/instance-setup-frontend.sh"

echo "=== 6. End-to-end check from the controller ==="
echo "-- frontend page:"
curl -s -o /dev/null -w "HTTP %{http_code}\n" "http://$FE_FIP/"
echo "-- /api/health via Nginx proxy:"
curl -s "http://$FE_FIP/api/health"; echo
echo "-- students via Nginx proxy:"
curl -s "http://$FE_FIP/api/students" | head -c 400; echo
echo "=== DONE: db=$DB_FIP backend=$BE_FIP frontend=$FE_FIP ==="
