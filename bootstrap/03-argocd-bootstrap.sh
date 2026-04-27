#!/usr/bin/env bash
# Phase 2: Bootstrap ArgoCD + app-of-apps
# Run AFTER editing apps/app-of-apps.yaml with your GitHub repo URL
set -euo pipefail

ARGOCD_VERSION="v2.11.3"
GITHUB_REPO="https://github.com/YOUR_USERNAME/homelab"  # <-- update this

# --- Install ArgoCD ---
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"

echo "==> Waiting for ArgoCD to be ready..."
kubectl rollout status deployment/argocd-server -n argocd --timeout=180s

# --- Get initial admin password ---
ARGOCD_PASSWORD=$(kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d)
echo ""
echo "==> ArgoCD admin password: $ARGOCD_PASSWORD"
echo "    Save this — you'll use it to log into the ArgoCD UI"
echo ""

# --- Apply the app-of-apps ---
# This single apply is the only manual kubectl apply you'll ever do
kubectl apply -f "$(dirname "$0")/../apps/app-of-apps.yaml"
echo "==> app-of-apps applied — ArgoCD will now manage all subsequent deployments"

echo ""
echo "Access ArgoCD UI:"
echo "  kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "  Open: https://localhost:8080 (admin / $ARGOCD_PASSWORD)"
echo ""
echo "To expose ArgoCD permanently, push apps/argocd/ingress.yaml to your repo."
