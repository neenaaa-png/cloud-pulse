#!/usr/bin/env bash
# Run ON the EC2 instance:  bash cloud/deploy-cloud.sh <dockerhub-username>
set -euo pipefail
USER_NAME="${1:?usage: deploy-cloud.sh <dockerhub-username>}"
cd "$(dirname "$0")/.."

kubectl apply -f k8s/configmap.yaml
sed "s#YOUR_DOCKERHUB_USERNAME#${USER_NAME}#" k8s/deployment.yaml | kubectl apply -f -
kubectl apply -f k8s/service.yaml
kubectl apply -f cloud/ingress.yaml          # app on port 80 through K3s's Traefik
kubectl apply -f cloud/deploy-rbac.yaml      # limited identity for GitHub Actions
kubectl rollout status deployment/cloudpulse --timeout=180s

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts || true
helm repo add grafana-community https://grafana-community.github.io/helm-charts || true
helm repo update
helm upgrade --install prometheus prometheus-community/prometheus -f monitoring/prometheus-values.yaml
helm upgrade --install grafana grafana-community/grafana -f monitoring/grafana-values.yaml \
  --set-file dashboards.default.cloudpulse.json=monitoring/grafana/cloudpulse-dashboard.json

kubectl get pods
echo
echo "App:     http://<EC2-PUBLIC-IP>/dashboard"
echo "Grafana: from your laptop, open an SSH tunnel (see docs/CLOUD_EC2_K3S.md)"
