# One-time setup script for Windows students: checks Docker, creates traefik_net,
# and copies .env.example -> .env across all chapters (without overwriting existing .env).
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $repoRoot

Write-Host "1. Checking Docker & Docker Compose..."
docker --version
docker compose version

Write-Host "2. Ensuring shared Docker network 'traefik_net' exists..."
docker network inspect traefik_net *> $null
if ($LASTEXITCODE -ne 0) {
  docker network create traefik_net | Out-Null
  Write-Host "   Created network: traefik_net"
} else {
  Write-Host "   Network already exists: traefik_net"
}

Write-Host "3. Creating missing .env files from .env.example..."
$createdEnv = 0
Get-ChildItem -Path (Join-Path $repoRoot "examples") -Recurse -Filter ".env.example" | ForEach-Object {
  $envPath = Join-Path $_.DirectoryName ".env"
  if (-not (Test-Path $envPath)) {
    Copy-Item $_.FullName $envPath
    $createdEnv++
    Write-Host "   Created: $($envPath.Substring($repoRoot.Length + 1))"
  }
}
Write-Host "   Total .env files created: $createdEnv"

Write-Host ""
Write-Host "Lab environment ready! Start with Chapter 00 -> examples/00-what-is-traefik/README.md"
