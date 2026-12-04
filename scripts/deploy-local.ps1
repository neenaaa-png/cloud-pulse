# Deploys CloudPulse + Prometheus + Grafana to Minikube.
#
# Option 1, build the image inside Minikube (no Docker Hub needed):
#   powershell -ExecutionPolicy Bypass -File scripts\deploy-local.ps1
# Option 2, use the image GitHub Actions pushed to Docker Hub:
#   powershell -ExecutionPolicy Bypass -File scripts\deploy-local.ps1 -DockerHubUser yourname

param(
    [string]$DockerHubUser = "",
    [switch]$SkipMonitoring
)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)

# 1. Start Minikube if it isn't running (sized for an 8 GB laptop)
minikube status *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Starting Minikube..." -ForegroundColor Cyan
    minikube start --driver=docker --cpus=2 --memory=3072
}
kubectl get nodes

# 2. Choose the image
if ($DockerHubUser) {
    $image = "$DockerHubUser/cloudpulse:latest"
} else {
    $image = "cloudpulse:1.0"
    Write-Host "Building $image inside Minikube..." -ForegroundColor Cyan
    minikube image build -t $image .
}

# 3. Deploy the app
Write-Host "Deploying CloudPulse with image $image" -ForegroundColor Cyan
kubectl apply -f k8s/configmap.yaml
(Get-Content k8s/deployment.yaml -Raw) -replace 'YOUR_DOCKERHUB_USERNAME/cloudpulse:latest', $image | kubectl apply -f -
kubectl apply -f k8s/service.yaml
kubectl rollout status deployment/cloudpulse --timeout=180s

# 4. Monitoring
if (-not $SkipMonitoring) {
    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>$null
    helm repo add grafana-community https://grafana-community.github.io/helm-charts 2>$null
    helm repo update

    Write-Host "Installing Prometheus..." -ForegroundColor Cyan
    helm upgrade --install prometheus prometheus-community/prometheus -f monitoring/prometheus-values.yaml

    Write-Host "Installing Grafana..." -ForegroundColor Cyan
    helm upgrade --install grafana grafana-community/grafana -f monitoring/grafana-values.yaml `
        --set-file dashboards.default.cloudpulse.json=monitoring/grafana/cloudpulse-dashboard.json

    kubectl rollout status deployment/prometheus-server --timeout=300s
    kubectl rollout status deployment/grafana --timeout=300s
}

kubectl get pods
Write-Host ""
Write-Host "All deployed. Next:" -ForegroundColor Green
Write-Host "  App:        kubectl port-forward svc/cloudpulse-service 8000:8000   -> http://localhost:8000/dashboard"
Write-Host "  Prometheus: kubectl port-forward svc/prometheus-server 9090:80      -> http://localhost:9090"
Write-Host "  Grafana:    kubectl port-forward svc/grafana 3000:80                -> http://localhost:3000  (user admin)"
Write-Host "  Password:   scripts\grafana-password.ps1"
