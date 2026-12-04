#!/usr/bin/env bash
set -euo pipefail

echo "Waiting for Flux to create deployments in namespace demo..."
for i in $(seq 1 30); do
  if kubectl -n demo get deployment cloudpulse prometheus grafana >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

echo "Waiting for rollouts of cloudpulse, prometheus, and grafana..."
kubectl -n demo rollout status deployment/cloudpulse --timeout=180s
kubectl -n demo rollout status deployment/prometheus --timeout=180s
kubectl -n demo rollout status deployment/grafana --timeout=180s

NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null || true)
TARGET_HOST="${NODE_IP:-127.0.0.1}"

echo ""
echo "=== GET http://${TARGET_HOST}:30080/ ==="
curl -fsS "http://${TARGET_HOST}:30080/"
echo ""

echo ""
echo "=== GET http://${TARGET_HOST}:30080/metrics (first 25 lines) ==="
curl -fsS "http://${TARGET_HOST}:30080/metrics" | head -n 25

echo ""
echo "=== Flux GitRepository & Kustomizations ==="
flux get sources git
flux get kustomizations

echo ""
echo "=== Pods & Services in demo namespace ==="
kubectl -n demo get pods,svc
