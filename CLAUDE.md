# Homelab Platform — Claude Context

## What this project is

A production-grade, self-hosted Kubernetes homelab running on a single bare-metal Linux machine
converted from a Windows PC. The goal is twofold: a functional personal homelab (media server,
private cloud, password manager) and a portfolio project covering senior SRE/DevOps skill gaps.

## Hardware

See [hardware/specs.md](hardware/specs.md) for full specs. Summary:
- **CPU:** AMD Ryzen 5 2600 (6c/12t, 3.9 GHz)
- **RAM:** 16 GB DDR4 (2 free slots — max 64 GB)
- **OS Drive:** 512 GB SATA SSD → Ubuntu root + k3s + Longhorn PV pool
- **Media Drive:** 2 TB HDD → `/data/media` (Jellyfin, Nextcloud)
- **GPU:** AMD RX 480 8 GB → Jellyfin VAAPI hardware transcoding
- **PSU:** 650W ATX Semi-Modular

## Architecture

Single-node k3s cluster on Ubuntu 24.04 LTS with:
- **GitOps:** ArgoCD app-of-apps — every service deployed via git push, never manual kubectl
- **Ingress:** Traefik v3 with cert-manager + Let's Encrypt wildcard TLS
- **Service Mesh:** Istio ambient mode (mTLS between all workloads)
- **Storage:** Longhorn (SSD pool for PVCs) + HDD hostPath for media
- **Database:** CloudNativePG (Postgres operator)
- **Cache:** Dragonfly (Redis-compatible, multi-threaded)
- **Observability:** kube-prometheus-stack + OpenTelemetry Collector + Loki
- **DNS:** Pi-hole (network) + CoreDNS (in-cluster)
- **VPN:** WireGuard for remote access
- **Custom operator:** homelab-operator (Go/kubebuilder) — monitors services, restarts degraded pods, Telegram alerts

Personal services: Jellyfin · Nextcloud · Vaultwarden · Homepage dashboard · Gitea

## Repository Structure

```
homelab/
├── hardware/specs.md            ← Physical machine specs
├── bootstrap/                   ← Run once, in order, on the bare-metal machine
│   ├── 01-os-setup.sh           ← Ubuntu hardening, static IP, AMD drivers
│   ├── 02-k3s-install.sh        ← k3s + helm + argocd CLI
│   ├── 03-argocd-bootstrap.sh   ← ArgoCD install + app-of-apps (only manual apply)
│   └── 04-wireguard-setup.sh    ← WireGuard VPN server + client config
├── apps/                        ← ArgoCD Application manifests (one dir per service)
│   ├── app-of-apps.yaml         ← Root ArgoCD app — manages everything in apps/
│   ├── argocd/
│   ├── cert-manager/            ← ClusterIssuer + wildcard cert included
│   ├── traefik/
│   ├── longhorn/
│   ├── cloudnative-pg/          ← Operator + Cluster CR included
│   ├── dragonfly/               ← Redis-compatible cache
│   ├── monitoring/              ← kube-prometheus-stack + OTEL Collector
│   ├── pihole/
│   ├── istio/
│   ├── jellyfin/
│   ├── nextcloud/
│   ├── vaultwarden/
│   ├── homepage/
│   └── gitea/
├── charts/
│   ├── homelab-operator/        ← Helm chart for the Go operator
│   └── personal-services/       ← Umbrella chart for personal apps
├── overlays/
│   ├── dev/kustomization.yaml   ← Dev namespace overlay
│   └── prod/kustomization.yaml  ← Prod namespace overlay
├── operator/                    ← Go source for homelab-operator
│   ├── cmd/main.go
│   ├── api/v1alpha1/            ← HomelabService CRD types
│   ├── internal/controller/     ← Reconciler logic
│   └── Dockerfile
├── dashboards/                  ← Grafana dashboard JSON
├── docs/
│   ├── decisions/               ← Architecture Decision Records
│   └── runbooks/                ← Operational playbooks
└── .github/workflows/
    ├── lint.yaml                ← Helm lint + YAML lint + Kustomize validate
    └── operator-build.yaml      ← Go test + Docker build + push to GHCR
```

## Build Phases (current status)

- [ ] Phase 1 — Bare metal Ubuntu install + hardening
- [ ] Phase 2 — k3s + ArgoCD + first git push deploy
- [ ] Phase 3 — TLS, DNS, Longhorn, Postgres, OTEL
- [ ] Phase 4 — Personal services (Jellyfin, Nextcloud, Vaultwarden, Homepage)
- [ ] Phase 5 — WireGuard VPN + Istio service mesh
- [ ] Phase 6 — Go operator + Datadog integration

## Key Configuration Points

Before Phase 1:
- **Nothing to configure** — start by running `bootstrap/01-os-setup.sh`

Before Phase 2:
- Edit `apps/app-of-apps.yaml`: replace `YOUR_USERNAME` with your GitHub username

Before Phase 3 (cert-manager):
- Register a domain (or use duckdns.org for free)
- Get a Cloudflare API token with Zone:DNS edit permission
- Replace all `homelab.example.com` occurrences with your actual domain
- `grep -r "homelab.example.com" apps/` to find all occurrences

Before Phase 6 (operator):
- Replace `YOUR_USERNAME` in `operator/go.mod`, `operator/cmd/main.go`, `operator/internal/controller/`
- Optional: create Telegram bot via @BotFather, set in `charts/homelab-operator/values.yaml`

## Secrets Management

Secrets are NEVER committed to this repo. Create them manually with kubectl before ArgoCD syncs:

```bash
# cert-manager Cloudflare token
kubectl create secret generic cloudflare-api-token \
  --from-literal=api-token=YOUR_TOKEN -n cert-manager

# Nextcloud DB credentials
kubectl create secret generic nextcloud-db-credentials \
  --from-literal=username=nextcloud \
  --from-literal=password=YOUR_PASSWORD -n nextcloud

# Vaultwarden DB URL
kubectl create secret generic vaultwarden-db-credentials \
  --from-literal=DATABASE_URL="postgresql://vaultwarden:pass@postgres-main-rw.databases/vaultwarden" \
  -n vaultwarden

# Telegram alerts (optional)
kubectl create secret generic homelab-operator-telegram \
  --from-literal=TELEGRAM_TOKEN=YOUR_BOT_TOKEN \
  --from-literal=TELEGRAM_CHAT_ID=YOUR_CHAT_ID \
  -n homelab-operator
```

## Workflow

Every change to the cluster goes through Git:
1. Edit a file in this repo
2. `git push`
3. ArgoCD detects the change and syncs within 3 minutes
4. Never run `kubectl apply` manually except for secrets

## Operator Development

```bash
cd operator
go mod tidy
go test ./...
make docker-build docker-push IMG=ghcr.io/YOUR_USERNAME/homelab-operator:latest
```

## Domain Replacement

When you have a real domain, replace all occurrences in one shot:
```bash
grep -rl "homelab.example.com" . | xargs sed -i 's/homelab.example.com/YOUR_DOMAIN/g'
```

## Skill Gaps This Covers

From gap analysis (56 applications analyzed):
| Gap | Priority | Score |
|---|---|---|
| ArgoCD | CRITICAL | 50 |
| Networking | CRITICAL | 24 |
| Go (operator) | CRITICAL | 260 |
| Helm | HIGH | 16 |
| Kustomize | HIGH | 12 |
| OpenTelemetry | HIGH | 12 |
| TLS | HIGH | 12 |
| DNS | HIGH | 12 |
| Istio | HIGH | 10 |
| Service Mesh | HIGH | 10 |
| Bare Metal | HIGH | 12 |
| Postgres | CRITICAL | 25 |
| Redis (Dragonfly) | HIGH | 12 |
