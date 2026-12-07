#!/usr/bin/env bash
# Force a static Host-Only address and persist it across reboots.
# Usage: sudo bash set-static.sh <ipv4-address>
set -euo pipefail
IP="${1:?usage: set-static.sh <ip>}"

# Prevent cloud-init from regenerating its own netplan file on next boot.
mkdir -p /etc/cloud/cloud.cfg.d
echo 'network: {config: disabled}' > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg

# NAT stays on DHCP; Host-Only gets the fixed address.
cat > /etc/netplan/50-cloud-init.yaml <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    enp0s3:
      dhcp4: true
    enp0s8:
      dhcp4: false
      addresses: [${IP}/24]
EOF
chmod 600 /etc/netplan/50-cloud-init.yaml

netplan apply
sleep 2
ip -br a
