#!/usr/bin/env bash
# One-time setup script for students: checks Docker, creates traefik_net,
# copies .env.example -> .env (without overwriting), sets chmod 600 on acme.json,
# and marks helper scripts executable.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "1. Checking Docker & Docker Compose..."
if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: 'docker' command was not found in PATH." >&2
  echo "Please install Docker Engine or Docker Desktop first: https://docs.docker.com/get-docker/" >&2
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "ERROR: 'docker compose' (Compose v2 plugin) was not found." >&2
  echo "Please install the Docker Compose plugin (e.g. 'sudo apt install docker-compose-plugin') or update Docker Desktop." >&2
  exit 1
fi

if ! docker info >/dev/null 2>&1; then
  echo "ERROR: Docker is installed, but the Docker daemon is not running." >&2
  echo "Please start Docker (e.g. 'sudo systemctl start docker' or launch Docker Desktop) and re-run this script." >&2
  exit 1
fi

docker --version
docker compose version

echo "2. Ensuring shared Docker network 'traefik_net' exists..."
if ! docker network inspect traefik_net >/dev/null 2>&1; then
  docker network create traefik_net >/dev/null
  echo "   Created network: traefik_net"
else
  echo "   Network already exists: traefik_net"
fi

echo "3. Creating missing .env files from .env.example..."
created_env=0
while IFS= read -r -d '' ex_file; do
  env_file="${ex_file%.example}"
  if [[ ! -f "$env_file" ]]; then
    cp -a "$ex_file" "$env_file"
    created_env=$((created_env + 1))
    echo "   Created: ${env_file#"$REPO_ROOT"/}"
  fi
done < <(find "$REPO_ROOT/chapters" -name ".env.example" -print0)
echo "   Total .env files created: $created_env"

echo "4. Setting secure permissions (chmod 600) on acme.json files..."
while IFS= read -r -d '' acme_file; do
  chmod 600 "$acme_file"
  echo "   chmod 600: ${acme_file#"$REPO_ROOT"/}"
done < <(find "$REPO_ROOT/chapters" -name "acme.json" -print0)

echo "5. Marking shell scripts executable (chmod +x)..."
find "$REPO_ROOT" -maxdepth 3 -name "*.sh" -exec chmod +x {} +

echo ""
echo "Lab environment ready! Start with Chapter 00 -> chapters/00-what-is-traefik/README.md"
echo "Tip: Edit ONLY .env in any chapter, then run ../../scripts/set-env.sh to sync traefik.yml & dynamic configs."
