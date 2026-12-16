# Quick health check for Windows students to verify Traefik, Dashboard API, routers, and optional host routing.
# Usage: .\scripts\verify-lab.ps1 [-HostHeader "whoami.example.com"]
param(
  [string]$HostHeader = ""
)

$ErrorActionPreference = "Stop"
Write-Host "=== Traefik Lab Health Check ==="

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  Write-Host "[FAIL] 'docker' command not found." -ForegroundColor Red
  exit 1
}

docker network inspect traefik_net *> $null
if ($LASTEXITCODE -ne 0) {
  Write-Host "[FAIL] Docker network 'traefik_net' does not exist. Run: .\scripts\prepare-labs.ps1" -ForegroundColor Red
  exit 1
}
Write-Host "[PASS] Docker network 'traefik_net' exists." -ForegroundColor Green

$running = docker ps --filter "name=traefik" --format "{{.Names}} ({{.Image}})" | Select-Object -First 1
if (-not $running) {
  Write-Host "[FAIL] No running Traefik container found. Start a chapter compose stack first." -ForegroundColor Red
  exit 1
}
Write-Host "[PASS] Running container: $running" -ForegroundColor Green

try {
  $null = Invoke-RestMethod -Uri "http://127.0.0.1:8080/api/overview" -TimeoutSec 3
  Write-Host "[PASS] Traefik Dashboard API reachable at http://127.0.0.1:8080/dashboard/" -ForegroundColor Green
  $routers = Invoke-RestMethod -Uri "http://127.0.0.1:8080/api/http/routers" -TimeoutSec 3
  $enabled = ($routers | Where-Object { $_.status -eq "enabled" }).name
  $broken = $routers | Where-Object { $_.status -ne "enabled" }
  Write-Host "[INFO] Enabled HTTP routers ($($enabled.Count)): $($enabled -join ', ')"
  if ($broken.Count -gt 0) {
    Write-Host "[WARN] Broken/Disabled HTTP routers ($($broken.Count)):" -ForegroundColor Yellow
    foreach ($b in $broken) {
      Write-Host "       - $($b.name): $($b.error -join '; ')" -ForegroundColor Yellow
    }
  }
} catch {
  Write-Host "[INFO] Dashboard :8080/api/overview not exposed on localhost (normal for hardened Chapter 08+ stacks)."
}

if ($HostHeader -ne "") {
  try {
    $resp = Invoke-WebRequest -Uri "http://127.0.0.1/" -Headers @{ Host = $HostHeader } -UseBasicParsing -TimeoutSec 5
    Write-Host "[INFO] Request to Host '$HostHeader' on http://127.0.0.1 returned HTTP $($resp.StatusCode)" -ForegroundColor Cyan
  } catch {
    $code = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { "ERR" }
    Write-Host "[INFO] Request to Host '$HostHeader' on http://127.0.0.1 returned HTTP $code" -ForegroundColor Yellow
  }
}

Write-Host "=== Verification Complete ==="
