# One-time setup script for Windows students: checks Docker, creates traefik_net,
# and copies .env.example -> .env across all chapters (without overwriting existing .env).
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $repoRoot

Write-Host "1. Checking Docker & Docker Compose..."
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
  Write-Host "ERROR: 'docker' command was not found in PATH." -ForegroundColor Red
  Write-Host "Please install Docker Desktop (or Rancher Desktop): https://docs.docker.com/get-docker/" -ForegroundColor Yellow
  exit 1
}

cmd /c "docker compose version >nul 2>&1"
if ($LASTEXITCODE -ne 0) {
  Write-Host "ERROR: 'docker compose' (Compose v2 plugin) was not found." -ForegroundColor Red
  Write-Host "Please update Docker Desktop or install the Docker Compose plugin." -ForegroundColor Yellow
  exit 1
}

cmd /c "docker info >nul 2>&1"
if ($LASTEXITCODE -ne 0) {
  Write-Host "ERROR: Docker is installed, but the Docker daemon is not running." -ForegroundColor Red
  Write-Host "Please start Docker Desktop / Rancher Desktop and re-run this script." -ForegroundColor Yellow
  exit 1
}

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
Get-ChildItem -Path (Join-Path $repoRoot "chapters") -Recurse -Filter ".env.example" | ForEach-Object {
  $envPath = Join-Path $_.DirectoryName ".env"
  if (-not (Test-Path $envPath)) {
    Copy-Item $_.FullName $envPath
    $createdEnv++
    Write-Host "   Created: $($envPath.Substring($repoRoot.Length + 1))"
  }
}
Write-Host "   Total .env files created: $createdEnv"

Write-Host ""
Write-Host "Lab environment ready! Start with Chapter 00 -> chapters/00-what-is-traefik/README.md"
Write-Host "Tip: Edit ONLY .env in any chapter, then run ..\..\scripts\set-env.ps1 to sync traefik.yml & dynamic configs."
