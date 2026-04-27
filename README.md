# Homelab Platform

A production-grade, self-hosted Kubernetes homelab running on a single bare-metal machine. Built as both a functional personal cloud and a portfolio project targeting senior SRE/DevOps skills.

**Stack:** k3s · ArgoCD · Traefik · cert-manager · Longhorn · CloudNativePG · Dragonfly · Istio · kube-prometheus-stack · OpenTelemetry · WireGuard

**Services:** Jellyfin · Nextcloud · Vaultwarden · Gitea · Pi-hole · Homepage dashboard

---

## Table of Contents

- [Hardware](#hardware)
- [Architecture](#architecture)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
  - [Phase 1 — OS Setup](#phase-1--os-setup)
  - [Phase 2 — k3s + ArgoCD](#phase-2--k3s--argocd)
  - [Phase 3 — TLS, DNS, Storage, Databases](#phase-3--tls-dns-storage-databases)
  - [Phase 4 — Personal Services](#phase-4--personal-services)
  - [Phase 5 — VPN + Service Mesh](#phase-5--vpn--service-mesh)
  - [Phase 6 — Go Operator](#phase-6--go-operator)
- [Applications](#applications)
- [Custom Operator](#custom-operator)
- [Secrets Management](#secrets-management)
- [Kustomize Overlays](#kustomize-overlays)
- [CI/CD](#cicd)
- [Runbooks](#runbooks)
- [Architecture Decisions](#architecture-decisions)
- [Skill Coverage](#skill-coverage)

---

## Hardware

| Component | Spec |
|---|---|
| CPU | AMD Ryzen 5 2600 — 6c/12t, 3.9 GHz, 65W |
| RAM | 16 GB DDR4-2666 (2 of 4 slots — expandable to 64 GB) |
| OS Drive | 512 GB SATA SSD — 50 GB root + ~400 GB Longhorn PV pool |
| Media Drive | 2 TB HDD (7200 RPM) — `/data/media` for Jellyfin / Nextcloud |
| GPU | AMD Radeon RX 480 8 GB — VAAPI hardware transcoding for Jellyfin |
| PSU | 650 W ATX semi-modular |

See [hardware/specs.md](hardware/specs.md) for full specs including expansion slots and storage layout.

---

## Architecture

```
Internet
    │
    ▼
WireGuard VPN (port 51820)
    │
    ▼
Traefik v3 (ports 80/443) ──► cert-manager (Let's Encrypt wildcard TLS)
    │
    ▼
k3s (single-node) ──► ArgoCD (GitOps, app-of-apps)
    │
    ├── Istio ambient mode (mTLS between all workloads)
    ├── Longhorn (SSD-backed PVCs)
    ├── CloudNativePG (postgres-main cluster)
    ├── Dragonfly (Redis-compatible cache)
    ├── kube-prometheus-stack + OpenTelemetry Collector + Loki
    └── Pi-hole (DNS) + CoreDNS (in-cluster)
```

**GitOps workflow:** every cluster change goes through git. ArgoCD polls the repo and syncs within 3 minutes of a push. `kubectl apply` is only used for secrets (which are never committed).

---

## Repository Structure

```
homelab/
├── hardware/specs.md            ← Physical machine specs
├── bootstrap/                   ← Run once, in order, on the bare-metal machine
│   ├── 01-os-setup.sh           ← Ubuntu hardening, static IP, AMD GPU drivers
│   ├── 02-k3s-install.sh        ← k3s + Helm + ArgoCD CLI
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
│   ├── dev/kustomization.yaml   ← Dev namespace overlay (reduced replicas)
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

---

## Getting Started

### Prerequisites

- A machine meeting the [hardware specs](hardware/specs.md)
- Ubuntu Server 24.04 LTS installed
- A registered domain with DNS managed by Cloudflare
- A Cloudflare API token with `Zone:DNS` edit permission

### Phase 1 — OS Setup

```bash
# After Ubuntu install, run as your non-root user:
bash bootstrap/01-os-setup.sh
```

**What it does:**
- Sets a static IP via Netplan (edit `YOUR_SERVER_IP` / `YOUR_GATEWAY_IP` at the top of the script first)
- Hardens SSH: disables password auth, disables root login
- Configures UFW: allows SSH (22), HTTP (80), HTTPS (443), WireGuard (51820)
- Enables unattended security upgrades
- Installs AMD VAAPI drivers for Jellyfin GPU transcoding

### Phase 2 — k3s + ArgoCD

```bash
bash bootstrap/02-k3s-install.sh   # installs k3s, Helm, ArgoCD CLI
```

Before running phase 3, edit `apps/app-of-apps.yaml` and replace `YOUR_USERNAME` with your GitHub username.

```bash
bash bootstrap/03-argocd-bootstrap.sh  # deploys ArgoCD + applies app-of-apps
```

ArgoCD will now manage all subsequent deployments via git push.

### Phase 3 — TLS, DNS, Storage, Databases

Replace all placeholder domains before pushing:

```bash
grep -rl "homelab.example.com" . | xargs sed -i 's/homelab.example.com/YOUR_DOMAIN/g'
```

Create the required secrets (see [Secrets Management](#secrets-management)), then push. ArgoCD will deploy cert-manager, Traefik, Longhorn, CloudNativePG, and Dragonfly automatically.

### Phase 4 — Personal Services

After Phase 3 is healthy, create secrets for each service (see [Secrets Management](#secrets-management)) and push. ArgoCD will deploy Jellyfin, Nextcloud, Vaultwarden, Pi-hole, Homepage, and Gitea.

### Phase 5 — VPN + Service Mesh

```bash
bash bootstrap/04-wireguard-setup.sh
```

Edit `YOUR_SERVER_IP` and `YOUR_LAN_SUBNET` at the top of the script first. The script generates server and client keypairs and prints a ready-to-use client config. Istio ambient mode is deployed via ArgoCD alongside this phase.

### Phase 6 — Go Operator

Replace `YOUR_USERNAME` in the operator source, then build and push:

```bash
cd operator
go mod tidy
go test ./...
make docker-build docker-push IMG=ghcr.io/YOUR_USERNAME/homelab-operator:latest
```

The operator Helm chart in `charts/homelab-operator/` is deployed by ArgoCD once the image is available.

---

## Applications

| App | Chart | Version | Namespace | Ingress |
|---|---|---|---|---|
| ArgoCD | argo-cd | 7.* | argocd | argocd.YOUR_DOMAIN |
| Traefik | traefik | 26.* | traefik | — |
| cert-manager | cert-manager | v1.15.* | cert-manager | — |
| Longhorn | longhorn | 1.6.* | longhorn-system | longhorn.YOUR_DOMAIN |
| CloudNativePG | cloudnative-pg | 0.21.* | databases | — |
| Dragonfly | dragonfly-operator | 1.* | databases | — |
| Monitoring | kube-prometheus-stack | 60.* | monitoring | grafana.YOUR_DOMAIN |
| Istio | istio/base + istiod | 1.22.* | istio-system | — |
| Pi-hole | pihole | 2.* | pihole | pihole.YOUR_DOMAIN |
| Jellyfin | personal-services | local | media | jellyfin.YOUR_DOMAIN |
| Nextcloud | nextcloud | 4.* | nextcloud | nextcloud.YOUR_DOMAIN |
| Vaultwarden | vaultwarden | 0.23.* | vaultwarden | vault.YOUR_DOMAIN |
| Gitea | gitea | 10.* | gitea | git.YOUR_DOMAIN |
| Homepage | homepage | 1.* | homepage | home.YOUR_DOMAIN |

### Notable configuration

**Longhorn** — single-replica storage class (no HA, single node). Default data path `/var/lib/longhorn` on the SSD. Optional Backblaze B2 backup target.

**CloudNativePG** — one Postgres instance (`postgres-main`) shared by Nextcloud, Vaultwarden, and Gitea. Configured with `max_connections=100`, `shared_buffers=256MB`. PodMonitor included.

**Dragonfly** — Redis-compatible, multi-threaded. Used as cache and session store for Gitea and Nextcloud.

**Jellyfin** — bind-mounts `/data/media` from the host HDD. AMD RX 480 exposed via VAAPI for hardware transcoding.

**Monitoring** — Prometheus with 30-day retention on a 50 Gi Longhorn PVC. OpenTelemetry Collector deployed alongside for traces. Grafana dashboards in `dashboards/`.

**Istio** — ambient mode (no sidecar injection), mTLS enforced between all workloads. Traces forwarded to the OTEL Collector over Zipkin.

---

## Custom Operator

The `homelab-operator` is a Go/kubebuilder controller that monitors Deployments for degradation and restarts them automatically.

### HomelabService CRD

```yaml
apiVersion: homelab.example.com/v1alpha1
kind: HomelabService
metadata:
  name: jellyfin-watcher
  namespace: media
spec:
  serviceName: jellyfin          # Deployment to watch
  namespace: media
  degradedThresholdSeconds: 120  # restart after 2 min degraded (default)
  telegramChatID: "YOUR_CHAT_ID" # optional — omit to disable alerts
```

**Status fields:** `phase` (Healthy / Degraded / Recovering / Unknown), `lastChecked`, `restartCount`, `message`.

### Helm values

| Value | Default | Description |
|---|---|---|
| `image.repository` | `ghcr.io/YOUR_USERNAME/homelab-operator` | Image repo |
| `image.tag` | `latest` | Image tag |
| `replicaCount` | `1` | Controller replicas |
| `reconcileIntervalSeconds` | `60` | How often to check each service |
| `telegram.enabled` | `false` | Enable Telegram alerts |
| `telegram.existingSecret` | — | Secret with `TELEGRAM_TOKEN` + `TELEGRAM_CHAT_ID` |
| `metrics.serviceMonitor.enabled` | `true` | Prometheus scrape target |
| `resources.limits` | `100m / 128Mi` | CPU / memory limits |

### Building

```bash
cd operator
go test ./...
make docker-build docker-push IMG=ghcr.io/YOUR_USERNAME/homelab-operator:latest
```

---

## Secrets Management

Secrets are never committed. Create them with `kubectl` before ArgoCD syncs each phase.

```bash
# cert-manager — Cloudflare DNS solver
kubectl create secret generic cloudflare-api-token \
  --from-literal=api-token=YOUR_TOKEN \
  -n cert-manager

# Nextcloud — database credentials
kubectl create secret generic nextcloud-db-credentials \
  --from-literal=username=nextcloud \
  --from-literal=password=YOUR_PASSWORD \
  -n nextcloud

# Vaultwarden — database URL
kubectl create secret generic vaultwarden-db-credentials \
  --from-literal=DATABASE_URL="postgresql://vaultwarden:pass@postgres-main-rw.databases/vaultwarden" \
  -n vaultwarden

# Gitea — admin credentials
kubectl create secret generic gitea-admin-credentials \
  --from-literal=username=admin \
  --from-literal=password=YOUR_PASSWORD \
  -n gitea

# homelab-operator — Telegram alerts (optional)
kubectl create secret generic homelab-operator-telegram \
  --from-literal=TELEGRAM_TOKEN=YOUR_BOT_TOKEN \
  --from-literal=TELEGRAM_CHAT_ID=YOUR_CHAT_ID \
  -n homelab-operator
```

---

## Kustomize Overlays

Overlays allow deploying subsets of services to different namespaces without duplicating manifests.

**Dev overlay** (`overlays/dev/`) — deploys Jellyfin and Nextcloud into the `dev` namespace with all Deployments patched to 1 replica.

**Prod overlay** (`overlays/prod/`) — deploys Jellyfin, Nextcloud, Vaultwarden, Homepage, and Gitea into the `prod` namespace using chart-default replica counts.

```bash
# Validate overlays (also runs in CI)
kubectl kustomize overlays/dev
kubectl kustomize overlays/prod
```

---

## CI/CD

Two GitHub Actions workflows run on every push.

### lint.yaml

| Job | What it does |
|---|---|
| `helm-lint` | Lints `charts/homelab-operator` and `charts/personal-services` with Helm v3.15 |
| `yaml-lint` | Validates all YAML files (max line length 150, only `true`/`false` for booleans) |
| `kustomize-validate` | Builds both overlays to catch kustomization errors |

### operator-build.yaml

| Job | Trigger | What it does |
|---|---|---|
| `test` | All branches | `go test ./...` with Go 1.22 |
| `build-push` | `main` branch only | Builds Docker image, pushes to GHCR with `:<git-sha>` and `:latest` tags |

---

## Runbooks

Operational playbooks live in [docs/runbooks/](docs/runbooks/).

### [Node Not Ready](docs/runbooks/node-not-ready.md)

Triggered when `kubectl get nodes` shows `NotReady`. Common causes:

1. **k3s crashed** — `sudo systemctl restart k3s`
2. **Disk pressure** — see disk-full runbook
3. **Memory OOM** — evict non-critical pods
4. **Network partition** — check connectivity to DNS and the API server (`https://YOUR_SERVER_IP:6443/healthz`)
5. **Longhorn manager stuck** — restart the stuck pod

### [Disk Full](docs/runbooks/disk-full.md)

Triggered by `NodeDiskUsage > 85%` or a Longhorn volume entering `Degraded` state.

Key resolution steps:
- **k3s image bloat:** `sudo k3s crictl rmi --prune`
- **Prometheus overflow:** reduce retention from 30d to 15d in `apps/monitoring/application.yaml`
- **Jellyfin transcodes:** safe to wipe `/data/media/transcodes/*`
- **Longhorn replica rebuild:** wait — temporarily doubles space usage during sync

---

## Architecture Decisions

ADRs live in [docs/decisions/](docs/decisions/).

### [ADR-001 — k3s over kubeadm](docs/decisions/ADR-001-k3s-over-kubeadm.md)

**Decision:** Use k3s instead of kubeadm.

**Rationale:** k3s uses 300–500 MB of RAM for the control plane vs kubeadm's 1.5–2.5 GB (SQLite vs etcd). On a 16 GB machine shared with Jellyfin and Nextcloud, that headroom matters. Installation is a single command, the distribution is CNCF-certified, and the HA upgrade path (embedded etcd) is available if the cluster grows.

**Consequence:** All standard tooling works identically. CKA exam kubeadm steps must be tested separately.

---

## Skill Coverage

Built to close specific gaps identified across 56 job applications:

| Skill | Priority |
|---|---|
| ArgoCD | Critical |
| Go (operator / kubebuilder) | Critical |
| Postgres (CloudNativePG) | Critical |
| Networking (Traefik, WireGuard, Istio) | Critical |
| Helm | High |
| Kustomize | High |
| OpenTelemetry | High |
| TLS / cert-manager | High |
| DNS (Pi-hole, CoreDNS) | High |
| Bare-metal Linux | High |
| Dragonfly / Redis | High |
| Istio / Service Mesh | High |
