#!/usr/bin/env bash
# Quick health check for students to verify Traefik, Dashboard API, routers, and optional host routing.
# Usage: ./scripts/verify-lab.sh [optional-host-header]
set -euo pipefail

TARGET_HOST="${1:-}"

echo "=== Traefik Lab Health Check ==="
if ! command -v docker >/dev/null 2>&1 || ! docker compose version >/dev/null 2>&1; then
  echo "[FAIL] Docker or Docker Compose not found." >&2
  exit 1
fi

if ! docker network inspect traefik_net >/dev/null 2>&1; then
  echo "[FAIL] Docker network 'traefik_net' does not exist. Run: ./scripts/prepare-labs.sh" >&2
  exit 1
else
  echo "[PASS] Docker network 'traefik_net' exists."
fi

RUNNING_TRAEFIK="$(docker ps --filter "name=traefik" --format "{{.Names}} ({{.Image}})" | head -n 1 || true)"
if [[ -z "$RUNNING_TRAEFIK" ]]; then
  echo "[FAIL] No running Traefik container found. Start one inside a chapter folder first." >&2
  exit 1
else
  echo "[PASS] Running container: $RUNNING_TRAEFIK"
fi

if command -v curl >/dev/null 2>&1; then
  if curl -sSf http://127.0.0.1:8080/api/overview >/dev/null 2>&1; then
    echo "[PASS] Traefik Dashboard API reachable at http://127.0.0.1:8080/dashboard/"
    python3 - <<'EOF' 2>/dev/null || true
import json, urllib.request
routers = json.loads(urllib.request.urlopen("http://127.0.0.1:8080/api/http/routers", timeout=3).read())
enabled = [r["name"] for r in routers if r.get("status") == "enabled"]
broken = [(r["name"], r.get("error", [])) for r in routers if r.get("status") != "enabled"]
print(f"[INFO] Enabled HTTP routers ({len(enabled)}): {', '.join(enabled[:12])}")
if broken:
    print(f"[WARN] Broken/Disabled HTTP routers ({len(broken)}):")
    for name, err in broken:
        print(f"       - {name}: {err}")
EOF
  else
    echo "[INFO] Dashboard :8080/api/overview not exposed on localhost (expected in hardened Chapter 08+ stacks)."
  fi

  if [[ -n "$TARGET_HOST" ]]; then
    HTTP_CODE="$(curl -s -o /dev/null -w "%{http_code}" -H "Host: ${TARGET_HOST}" http://127.0.0.1 || echo "000")"
    echo "[INFO] Request to Host '${TARGET_HOST}' on http://127.0.0.1 returned HTTP ${HTTP_CODE}"
  fi
fi

echo "=== Verification Complete ==="
