#!/usr/bin/env bash
# Phase 1: Ubuntu post-install hardening
# Run as your non-root user after Ubuntu Server 24.04 install
set -euo pipefail

STATIC_IP="YOUR_SERVER_IP"       # e.g. 192.168.1.100
GATEWAY="YOUR_GATEWAY_IP"        # e.g. 192.168.1.1
INTERFACE=$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')

echo "==> Detected interface: $INTERFACE"

# --- Static IP via Netplan ---
sudo tee /etc/netplan/00-installer-config.yaml > /dev/null <<EOF
network:
  version: 2
  ethernets:
    ${INTERFACE}:
      dhcp4: false
      addresses: [${STATIC_IP}/24]
      routes:
        - to: default
          via: ${GATEWAY}
      nameservers:
        addresses: [1.1.1.1, 8.8.8.8]
EOF
sudo chmod 600 /etc/netplan/00-installer-config.yaml
sudo netplan apply
echo "==> Static IP set to $STATIC_IP"

# --- SSH hardening ---
sudo sed -i 's/^#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config
sudo sed -i 's/^PermitRootLogin yes/PermitRootLogin no/' /etc/ssh/sshd_config
sudo systemctl restart ssh
echo "==> SSH hardened (password auth disabled)"

# --- UFW firewall ---
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp    # SSH
sudo ufw allow 80/tcp    # HTTP
sudo ufw allow 443/tcp   # HTTPS
sudo ufw allow 51820/udp # WireGuard
sudo ufw --force enable
echo "==> UFW enabled"

# --- Unattended security upgrades ---
sudo apt-get install -y unattended-upgrades
sudo dpkg-reconfigure --priority=low unattended-upgrades
echo "==> Unattended upgrades enabled"

# --- AMD GPU drivers for Jellyfin VAAPI ---
sudo apt-get install -y linux-headers-$(uname -r)
sudo add-apt-repository -y ppa:kisak/kisak-mesa
sudo apt-get update
sudo apt-get install -y mesa-va-drivers vainfo
echo "==> AMD VAAPI drivers installed"
vainfo || echo "WARNING: vainfo failed — check GPU driver installation"

# --- Mount drives ---
echo ""
echo "==> Available block devices:"
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT
echo ""
echo "Next steps:"
echo "  1. Identify your SSD (512 GB) and HDD (2 TB) with: lsblk"
echo "  2. Format SSD: sudo mkfs.ext4 /dev/sdX"
echo "  3. Format HDD: sudo mkfs.ext4 /dev/sdY"
echo "  4. Add to /etc/fstab:"
echo "     UUID=<ssd-uuid>  /                ext4  defaults  0  1"
echo "     UUID=<hdd-uuid>  /data/media      ext4  defaults,nofail  0  2"
echo "  5. Run 02-k3s-install.sh"
