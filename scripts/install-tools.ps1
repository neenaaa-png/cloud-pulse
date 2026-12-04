# Installs every missing tool with winget. Safe to run more than once.
# Run in PowerShell AS ADMINISTRATOR from the project folder:
#   powershell -ExecutionPolicy Bypass -File scripts\install-tools.ps1

$packages = [ordered]@{
    "code"     = "Microsoft.VisualStudioCode"
    "python"   = "Python.Python.3.12"
    "git"      = "Git.Git"
    "docker"   = "Docker.DockerDesktop"
    "kubectl"  = "Kubernetes.kubectl"
    "minikube" = "Kubernetes.minikube"
    "helm"     = "Helm.Helm"
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "winget not found. Install 'App Installer' from the Microsoft Store, then run this again." -ForegroundColor Red
    exit 1
}

# Docker Desktop needs WSL 2
wsl --status *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "Installing WSL 2 (needs a restart afterwards)..." -ForegroundColor Cyan
    wsl --install --no-distribution
}

foreach ($cmd in $packages.Keys) {
    $id = $packages[$cmd]
    if (Get-Command $cmd -ErrorAction SilentlyContinue) {
        Write-Host "Already installed: $id" -ForegroundColor Green
        continue
    }
    Write-Host "Installing $id ..." -ForegroundColor Cyan
    winget install -e --id $id --accept-source-agreements --accept-package-agreements
}

Write-Host ""
Write-Host "Done. Now:" -ForegroundColor Green
Write-Host " 1. Restart the laptop (needed for WSL and Docker Desktop)."
Write-Host " 2. Open Docker Desktop once and accept its terms; wait for 'Engine running'."
Write-Host " 3. Open a NEW PowerShell and run scripts\check-tools.ps1 to confirm."
