#!/usr/bin/env bash
# Stop and remove any leftover lab containers from earlier chapters and ensure traefik_net exists.
set -euo pipefail

CONTAINERS=(
  traefik traefik-debug traefik-tailscale socket-proxy
  whoami nginx apache portainer
  api-users api-orders api-service backend-app
  broken-red-router broken-502-app broken-404-app broken-504-app ch11-demo-app ch11-strict-app
  postgres redis prometheus jaeger grafana
  authelia protected-whoami secure-app crowdsec whoami-target
  app-brotli app-v1 app-v2 app-api app-web tap-collector
  primary-app backup-app spa-api error-page-service
  realip-demo traefik-certs-dumper tinyauth tinyauth-protected-app
  sablier sleepy-app traefik-kop-redis traefik-kop remote-app plugin-demo-app
)

echo "Cleaning up any leftover Traefik lab containers..."
for c in "${CONTAINERS[@]}"; do
  if docker ps -a --format '{{.Names}}' | grep -qx "$c"; then
    docker rm -f "$c" >/dev/null
    echo "  Removed: $c"
  fi
done

if ! docker network inspect traefik_net >/dev/null 2>&1; then
  docker network create traefik_net >/dev/null
  echo "Created shared network: traefik_net"
else
  echo "Shared network ready: traefik_net"
fi

echo "Done! You can now start your next chapter cleanly."
