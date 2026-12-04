# Shows which DevOps tools are installed on this Windows laptop.
# Run from the project folder:  powershell -ExecutionPolicy Bypass -File scripts\check-tools.ps1

$tools = @(
    @{ Name = "VS Code";  Cmd = "code";     Args = "--version";        Winget = "Microsoft.VisualStudioCode" },
    @{ Name = "Python";   Cmd = "python";   Args = "--version";        Winget = "Python.Python.3.12" },
    @{ Name = "Git";      Cmd = "git";      Args = "--version";        Winget = "Git.Git" },
    @{ Name = "Docker";   Cmd = "docker";   Args = "--version";        Winget = "Docker.DockerDesktop" },
    @{ Name = "kubectl";  Cmd = "kubectl";  Args = "version --client"; Winget = "Kubernetes.kubectl" },
    @{ Name = "Minikube"; Cmd = "minikube"; Args = "version --short";  Winget = "Kubernetes.minikube" },
    @{ Name = "Helm";     Cmd = "helm";     Args = "version --short";  Winget = "Helm.Helm" }
)

$missing = @()
foreach ($t in $tools) {
    if (Get-Command $t.Cmd -ErrorAction SilentlyContinue) {
        $v = (& $t.Cmd $t.Args.Split(" ") 2>&1 | Select-Object -First 1)
        Write-Host ("[OK]      {0,-9} {1}" -f $t.Name, $v) -ForegroundColor Green
    } else {
        Write-Host ("[MISSING] {0,-9} install with: winget install -e --id {1}" -f $t.Name, $t.Winget) -ForegroundColor Yellow
        $missing += $t.Winget
    }
}

# Is WSL 2 there? Docker Desktop needs it.
$wsl = (wsl --status 2>&1) -join " "
if ($LASTEXITCODE -eq 0) { Write-Host "[OK]      WSL" -ForegroundColor Green }
else { Write-Host "[MISSING] WSL       run in an ADMIN PowerShell: wsl --install   (then restart)" -ForegroundColor Yellow }

# Is the Docker engine actually running (Docker Desktop open)?
if (Get-Command docker -ErrorAction SilentlyContinue) {
    docker info *> $null
    if ($LASTEXITCODE -eq 0) { Write-Host "[OK]      Docker engine is running" -ForegroundColor Green }
    else { Write-Host "[WAIT]    Docker is installed but not running. Open Docker Desktop and wait for 'Engine running'." -ForegroundColor Yellow }
}

if ($missing.Count -eq 0) { Write-Host "`nEverything is installed." -ForegroundColor Green }
else { Write-Host "`nMissing: $($missing.Count). Run scripts\install-tools.ps1 to install them." -ForegroundColor Yellow }
