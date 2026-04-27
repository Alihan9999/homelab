#!/usr/bin/env bash
# Phase 2: k3s install + kubectl/helm setup
set -euo pipefail

K3S_VERSION="v1.30.2+k3s1"

# --- Prereqs for Longhorn ---
sudo apt-get install -y open-iscsi nfs-common
sudo systemctl enable --now iscsid
echo "==> iSCSI enabled (required for Longhorn)"

# --- Install k3s (Traefik disabled — we deploy our own via ArgoCD) ---
curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="${K3S_VERSION}" sh -s - \
  --disable traefik \
  --disable servicelb \
  --write-kubeconfig-mode 644 \
  --data-dir /var/lib/rancher/k3s

echo "==> k3s installed"
sudo systemctl status k3s --no-pager

# --- Local kubeconfig ---
mkdir -p ~/.kube
cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
chmod 600 ~/.kube/config
echo "==> kubeconfig written to ~/.kube/config"

kubectl get nodes

# --- Helm ---
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
echo "==> Helm installed: $(helm version --short)"

# --- ArgoCD CLI ---
ARGOCD_VERSION=$(curl -s https://api.github.com/repos/argoproj/argo-cd/releases/latest | grep tag_name | cut -d '"' -f 4)
curl -sSL -o /usr/local/bin/argocd \
  "https://github.com/argoproj/argo-cd/releases/download/${ARGOCD_VERSION}/argocd-linux-amd64"
chmod +x /usr/local/bin/argocd
echo "==> ArgoCD CLI installed: $(argocd version --client --short)"

echo ""
echo "Next: run 03-argocd-bootstrap.sh"
