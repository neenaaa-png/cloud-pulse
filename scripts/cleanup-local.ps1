# Removes CloudPulse from Minikube.
#   scripts\cleanup-local.ps1                 removes the app + Prometheus + Grafana
#   scripts\cleanup-local.ps1 -DeleteCluster  also deletes the whole Minikube cluster
#   scripts\cleanup-local.ps1 -DeleteCluster -RemoveImages  also removes local Docker images

param([switch]$DeleteCluster, [switch]$RemoveImages)
Set-Location (Split-Path $PSScriptRoot -Parent)

kubectl delete -f k8s/ --ignore-not-found
helm uninstall grafana 2>$null
helm uninstall prometheus 2>$null

kubectl get deployments,pods,services

if ($DeleteCluster) {
    minikube delete
    Write-Host "Minikube cluster deleted." -ForegroundColor Green
}
if ($RemoveImages) {
    docker rm -f cloudpulse 2>$null
    docker rmi cloudpulse:1.0 2>$null
    Write-Host "Local Docker images removed." -ForegroundColor Green
}
