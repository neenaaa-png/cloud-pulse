#!/usr/bin/env bash
# Run ON the EC2 instance.
#   bash cloud/cleanup-cloud.sh          Option A: remove CloudPulse + monitoring, keep K3s
#   bash cloud/cleanup-cloud.sh --all    Option B: also uninstall K3s (then delete the VM in AWS)
set -uo pipefail
cd "$(dirname "$0")/.."

kubectl delete -f cloud/ingress.yaml --ignore-not-found
kubectl delete -f cloud/deploy-rbac.yaml --ignore-not-found
kubectl delete -f k8s/ --ignore-not-found
helm uninstall grafana || true
helm uninstall prometheus || true
kubectl get deployments,pods,services

if [[ "${1:-}" == "--all" ]]; then
  sudo /usr/local/bin/k3s-uninstall.sh
  echo "K3s removed. Now terminate the EC2 instance in the AWS console (see docs/CLOUD_EC2_K3S.md)."
fi
