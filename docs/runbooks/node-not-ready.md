# Runbook: Node Not Ready

**Alert:** `kubectl get nodes` shows `NotReady`

## Diagnosis

```bash
# Check node conditions
kubectl describe node homelab | grep -A 10 Conditions

# Check k3s service
sudo systemctl status k3s
sudo journalctl -u k3s -n 100 --no-pager

# Check kubelet logs
sudo journalctl -u k3s -f
```

## Common causes

### 1. k3s crashed — restart it
```bash
sudo systemctl restart k3s
kubectl get nodes   # wait ~30s
```

### 2. Disk pressure (see disk-full runbook)
```bash
kubectl describe node homelab | grep -i "disk"
```

### 3. Memory pressure — OOMKilled pods
```bash
kubectl get events --all-namespaces --sort-by='.lastTimestamp' | grep -i oom
# Evict non-critical pods:
kubectl delete pod -n media <jellyfin-pod>
```

### 4. Network partition — check connectivity
```bash
ping 1.1.1.1
curl -k https://YOUR_SERVER_IP:6443/healthz
```

### 5. Longhorn manager stuck
```bash
kubectl get pods -n longhorn-system | grep -v Running
kubectl delete pod -n longhorn-system <stuck-pod>
```
