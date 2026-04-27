# Runbook: Disk Full

**Alert:** `NodeDiskUsage > 85%` or Longhorn volume shows `Degraded`

## Immediate triage

```bash
# Check overall disk usage
df -hT

# Find what's eating space
du -sh /var/lib/rancher/k3s/* | sort -rh | head -10
du -sh /var/lib/longhorn/* | sort -rh | head -10
du -sh /data/media/* | sort -rh | head -10

# Check Longhorn volume status
kubectl get volumes -n longhorn-system
```

## Common causes

### 1. k3s image cache bloat
```bash
# List all images
sudo k3s crictl images

# Remove unused images
sudo k3s crictl rmi --prune
```

### 2. Prometheus retention overflow
```bash
# Check Prometheus storage usage
kubectl exec -n monitoring prometheus-kube-prometheus-stack-prometheus-0 -- \
  du -sh /prometheus

# Lower retention if needed (edit kube-prometheus-stack values):
# prometheus.prometheusSpec.retention: 15d  (was 30d)
```

### 3. Longhorn replica building
```bash
# Check if a volume is actively rebuilding
kubectl get replicas -n longhorn-system
# Rebuilding replicas temporarily double volume space usage — wait for completion
```

### 4. Media drive full
```bash
df -h /data/media
# Jellyfin transcoding cache
du -sh /data/media/transcodes
# Safe to delete:
rm -rf /data/media/transcodes/*
```
