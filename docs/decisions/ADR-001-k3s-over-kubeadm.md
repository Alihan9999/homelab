# ADR-001: k3s over kubeadm for single-node homelab

**Status:** Accepted  
**Date:** 2026-04-26

## Context

The homelab runs on a single physical node (Ryzen 5 2600, 16 GB RAM). A Kubernetes distribution is needed that can run the control plane alongside 8–12 application workloads without starving them of memory.

## Decision

Use k3s instead of kubeadm/vanilla Kubernetes.

## Rationale

| Factor | kubeadm | k3s |
|---|---|---|
| Control plane RAM | ~1.5–2.5 GB (separate etcd + apiserver + scheduler + controller-manager) | ~300–500 MB (single binary, embedded SQLite) |
| Install complexity | Multi-step, preflight checks, separate etcd install | Single `curl \| sh` |
| CNCF conformance | Yes | Yes |
| Multi-node upgrade path | Built-in | Supported (swap SQLite for etcd) |
| Embedded ingress | No | Traefik (disabled — we deploy our own) |

On 16 GB with Istio, Prometheus, Longhorn, and 8+ application pods, saving 1–2 GB on the control plane is a meaningful improvement.

## Consequences

- k3s is CNCF-certified — all standard tooling (kubectl, Helm, ArgoCD, Istio) works identically.
- If the homelab grows to multi-node, k3s supports etcd HA mode and HA server configurations.
- The CKA exam tests kubeadm bootstrap steps specifically — if studying for CKA, test those steps in a VM separately.
