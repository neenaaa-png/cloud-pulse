# Sends requests to CloudPulse so the Grafana graphs have something to show.
# Start a port-forward first:  kubectl port-forward svc/cloudpulse-service 8000:8000
#   powershell -ExecutionPolicy Bypass -File scripts\generate-traffic.ps1 -Seconds 120

param(
    [string]$BaseUrl = "http://localhost:8000",
    [int]$Seconds = 120,
    [switch]$WithErrors
)

$paths = @("/", "/health", "/api/hello", "/api/hello?name=Evaluator", "/api/status", "/api/slow?seconds=0.3")
if ($WithErrors) { $paths += "/api/error?rate=1" }

$end = (Get-Date).AddSeconds($Seconds)
$count = 0
while ((Get-Date) -lt $end) {
    $p = Get-Random -InputObject $paths
    try { Invoke-WebRequest -UseBasicParsing -Uri "$BaseUrl$p" -TimeoutSec 10 | Out-Null } catch { }
    $count++
    if ($count % 25 -eq 0) { Write-Host "$count requests sent" }
    Start-Sleep -Milliseconds 200
}
Write-Host "Finished: $count requests" -ForegroundColor Green
