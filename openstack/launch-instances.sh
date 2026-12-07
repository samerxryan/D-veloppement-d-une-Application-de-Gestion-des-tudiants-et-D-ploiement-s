#!/bin/bash
# ============================================================================
# Launch the 3-tier Student Management System on the DevStack OpenStack cloud.
#
# Creates: keypair, admin router (external gateway), tier-scoped security
# groups, 3 Ubuntu instances (db / backend / frontend) and 3 floating IPs.
#
# Run on the OpenStack controller as user "sms":
#   bash ~/openstack-launch.sh
# ============================================================================
source /opt/stack/devstack/openrc admin admin
IMAGE="${IMAGE:-ubuntu-2604-gpt10g}"

echo "=== 1. Keypair ==="
if ! openstack keypair show sms-key >/dev/null 2>&1; then
  [ -f "$HOME/.ssh/sms_key" ] || ssh-keygen -t ed25519 -N "" -f "$HOME/.ssh/sms_key" >/dev/null
  openstack keypair create --public-key "$HOME/.ssh/sms_key.pub" sms-key
fi
openstack keypair list

echo "=== 2. Router with external gateway ==="
if ! openstack router show sms-router >/dev/null 2>&1; then
  openstack router create sms-router
  openstack router set sms-router --external-gateway public
  openstack router add subnet sms-router sms-subnet
fi
openstack router show sms-router -f value -c name -c status

echo "=== 3. Security group rules (tier scoped) ==="
rule() { openstack security group rule create "$@" >/dev/null 2>&1 || true; }
rule --protocol tcp --dst-port 22 sg-frontend
rule --protocol tcp --dst-port 80 sg-frontend
rule --protocol tcp --dst-port 22 sg-backend
rule --protocol tcp --dst-port 5000 --remote-group sg-frontend sg-backend
rule --protocol tcp --dst-port 22 sg-db
rule --protocol tcp --dst-port 5432 --remote-group sg-backend sg-db

echo "=== 4. Instances ==="
cat > "$HOME/ud.yaml" <<'UD'
#cloud-config
password: Sms_2026!
chpasswd: { expire: False }
ssh_pwauth: True
UD

launch() {
  local name=$1 sg=$2 flavor=$3
  if openstack server show "$name" >/dev/null 2>&1; then
    echo "$name already exists"
    return
  fi
  openstack server create --flavor "$flavor" --image "$IMAGE" --network sms-net \
    --security-group "$sg" --key-name sms-key --user-data "$HOME/ud.yaml" "$name"
}
launch db-inst sg-db sms.small
launch backend-inst sg-backend sms.small
launch frontend-inst sg-frontend sms.medium

echo "=== 5. Wait for ACTIVE ==="
for name in db-inst backend-inst frontend-inst; do
  st=""
  for i in $(seq 1 60); do
    st=$(openstack server show "$name" -f value -c status)
    [ "$st" = "ACTIVE" ] && break
    [ "$st" = "ERROR" ] && break
    sleep 5
  done
  echo "$name: $st"
done

echo "=== 6. Floating IPs ==="
for name in db-inst backend-inst frontend-inst; do
  fip=$(openstack server show "$name" -f value -c addresses | grep -oE '172\.24\.4\.[0-9]+' | head -1)
  if [ -z "$fip" ]; then
    fip=$(openstack floating ip create public -f value -c floating_ip_address)
    openstack server add floating ip "$name" "$fip"
  fi
  echo "$name -> $fip"
done

echo "=== 7. Result ==="
openstack server list
openstack floating ip list
