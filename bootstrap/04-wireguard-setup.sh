#!/usr/bin/env bash
# Phase 5: WireGuard VPN server setup
# Generates server keypair and a client config for your laptop
set -euo pipefail

SERVER_IP="YOUR_SERVER_IP"        # e.g. 192.168.1.100 — your LAN IP
VPN_SUBNET="10.42.0"             # e.g. 10.42.0 — VPN tunnel subnet (avoid clashing with LAN)
SERVER_VPN_IP="${VPN_SUBNET}.1"
CLIENT_VPN_IP="${VPN_SUBNET}.2"
INTERFACE=$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')

sudo apt-get install -y wireguard

# --- Generate server keys ---
wg genkey | sudo tee /etc/wireguard/server_private.key | \
  wg pubkey | sudo tee /etc/wireguard/server_public.key
sudo chmod 600 /etc/wireguard/server_private.key

SERVER_PRIVATE=$(sudo cat /etc/wireguard/server_private.key)
SERVER_PUBLIC=$(sudo cat /etc/wireguard/server_public.key)

# --- Generate client keys ---
wg genkey | tee /tmp/client_private.key | wg pubkey > /tmp/client_public.key
CLIENT_PRIVATE=$(cat /tmp/client_private.key)
CLIENT_PUBLIC=$(cat /tmp/client_public.key)

# --- Write server config ---
sudo tee /etc/wireguard/wg0.conf > /dev/null <<EOF
[Interface]
Address = ${SERVER_VPN_IP}/24
ListenPort = 51820
PrivateKey = ${SERVER_PRIVATE}
PostUp   = iptables -A FORWARD -i %i -j ACCEPT; iptables -t nat -A POSTROUTING -o ${INTERFACE} -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -t nat -D POSTROUTING -o ${INTERFACE} -j MASQUERADE

# Laptop
[Peer]
PublicKey = ${CLIENT_PUBLIC}
AllowedIPs = ${CLIENT_VPN_IP}/32
EOF

sudo chmod 600 /etc/wireguard/wg0.conf

# --- Enable IP forwarding ---
echo "net.ipv4.ip_forward=1" | sudo tee -a /etc/sysctl.conf
sudo sysctl -p

# --- Start WireGuard ---
sudo systemctl enable --now wg-quick@wg0
echo "==> WireGuard server started"

# --- Print client config ---
echo ""
echo "==> Client config (save to your laptop as ~/.config/wireguard/homelab.conf):"
echo "---"
cat <<EOF
[Interface]
Address = ${CLIENT_VPN_IP}/24
PrivateKey = ${CLIENT_PRIVATE}
DNS = ${SERVER_VPN_IP}

[Peer]
PublicKey = ${SERVER_PUBLIC}
Endpoint = ${SERVER_IP}:51820
AllowedIPs = YOUR_LAN_SUBNET/24, ${VPN_SUBNET}.0/24
PersistentKeepalive = 25
EOF
echo "---"
echo ""
echo "On your laptop: wg-quick up homelab"
echo "Test: ping ${SERVER_VPN_IP}"

# --- Cleanup temp keys ---
rm -f /tmp/client_private.key /tmp/client_public.key
