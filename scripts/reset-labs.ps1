# Stop and remove any leftover lab containers from earlier chapters and ensure traefik_net exists.
$ErrorActionPreference = "Stop"

$containers = @(
  "traefik", "traefik-debug", "traefik-tailscale", "socket-proxy",
  "whoami", "nginx", "apache", "portainer",
  "api-users", "api-orders", "api-service", "backend-app",
  "broken-red-router", "broken-502-app", "broken-404-app", "broken-504-app", "ch11-demo-app", "ch11-strict-app",
  "postgres", "redis", "prometheus", "jaeger", "grafana",
  "authelia", "protected-whoami", "secure-app", "crowdsec", "whoami-target",
  "app-brotli", "app-v1", "app-v2", "app-api", "app-web", "tap-collector",
  "primary-app", "backup-app", "spa-api", "error-page-service",
  "realip-demo", "traefik-certs-dumper", "tinyauth", "tinyauth-protected-app",
  "sablier", "sleepy-app", "traefik-kop-redis", "traefik-kop", "remote-app", "plugin-demo-app"
)

Write-Host "Cleaning up any leftover Traefik lab containers..."
$existing = docker ps -a --format "{{.Names}}"
foreach ($c in $containers) {
  if ($existing -contains $c) {
    docker rm -f $c | Out-Null
    Write-Host "  Removed: $c"
  }
}

docker network inspect traefik_net *> $null
if ($LASTEXITCODE -ne 0) {
  docker network create traefik_net | Out-Null
  Write-Host "Created shared network: traefik_net"
} else {
  Write-Host "Shared network ready: traefik_net"
}

Write-Host "Done! You can now start your next chapter cleanly."
