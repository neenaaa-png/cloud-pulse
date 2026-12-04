#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_USER:?Set GITHUB_USER (e.g. export GITHUB_USER=your-github-username)}"
: "${REPO:?Set REPO (e.g. export REPO=cloud-pulse)}"

BRANCH="master"

if ! command -v flux >/dev/null 2>&1; then
  echo "Installing Flux CLI..."
  curl -s https://fluxcd.io/install.sh | sudo bash
fi

echo "Running Flux pre-flight checks..."
flux check --pre

echo "Installing Flux source-controller and kustomize-controller..."
flux install --components=source-controller,kustomize-controller

echo "Creating demo namespace..."
kubectl create namespace demo --dry-run=client -o yaml | kubectl apply -f -

echo "Creating Grafana admin secret in demo namespace..."
GRAFANA_PASSWORD="${GRAFANA_ADMIN_PASSWORD:-$(openssl rand -base64 12)}"
kubectl -n demo create secret generic grafana-admin \
  --from-literal=admin-user=admin \
  --from-literal=admin-password="${GRAFANA_PASSWORD}" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Creating Flux GitRepository source (branch: ${BRANCH})..."
flux create source git cloudpulse \
  --url="https://github.com/${GITHUB_USER}/${REPO}.git" \
  --branch="${BRANCH}" \
  --interval=1m

echo "Creating Flux Kustomization pointing at ./k8s..."
flux create kustomization cloudpulse \
  --source=GitRepository/cloudpulse \
  --path="./k8s" \
  --prune=true \
  --interval=1m

echo ""
echo "Flux bootstrap complete."
echo "Grafana user: admin"
echo "To view Grafana password: kubectl -n demo get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d; echo"
