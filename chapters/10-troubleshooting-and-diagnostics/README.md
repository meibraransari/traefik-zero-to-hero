# 🩺 Chapter 10 — Troubleshooting & Diagnostics

When Traefik returns a `404 Not Found`, a `502 Bad Gateway`, a `504 Gateway Timeout`, or `TRAEFIK DEFAULT CERT`, you need systematic tools to inspect Traefik's live routing brain, logs, network paths, and ACME certificates.

---

## 👶 Beginner's Explanation (ELI5)
> *When the receptionist gets confused and gives a visitor a `404` or `502` error, you check the **security camera footage (`log` & `accessLog`)**, ask the **front desk status screen (`Dashboard & /api/rawdata`)**, verify **which hallways connect (`docker network`)**, and inspect the **ID vault (`acme.json`)** to pinpoint the exact bug in minutes instead of guessing.*

## 💡 Why do we need this?
> Production issues rarely print the answer in the browser. Knowing how to enable `DEBUG`/`TRACE` logs, filter JSON access logs (`OriginStatus` vs `DownstreamStatus`), query `/api/rawdata` and `/debug/vars`, and bypass DNS with `curl --resolve` turns hours of trial-and-error into a 2-minute fix.

---

## 🖼️ Architecture Diagram

![Troubleshooting and Logging Architecture](../../images/traefik_troubleshooting.jpg)
> **Diagram Explanation:** The 4-stage Traefik diagnostic pipeline: process debug logs, filtered JSON access logs, safe `acme.json` inspection, and live Dashboard / REST API verification.

---

## 🏗️ Traefik Debugging Pipeline

```
[ Problem: 404 / 502 / 504 / Untrusted Cert ]
                    │
┌───────────────────▼────────────────────┐
│ 1. Traefik UI & /api/rawdata           │ ──▶ Is the router Green, Red, or missing?
├────────────────────────────────────────┤
│ 2. Traefik Debug Logs (`docker logs`)  │ ──▶ ACME, DNS-01, provider & rule errors
├────────────────────────────────────────┤
│ 3. JSON Access Logs (`accessLog`)      │ ──▶ OriginStatus vs DownstreamStatus & latency
├────────────────────────────────────────┤
│ 4. Network, Port & TLS Isolation Tests │ ──▶ `docker network inspect`, `curl --resolve`
└────────────────────────────────────────┘
```

---

## ⚙️ Traefik Debug & Diagnostic Options (`traefik-debug.yml`)

### 1. Process Log Levels & Format (`log`)
Temporarily raise `log.level` in `traefik.yml` (or pass `--log.level=DEBUG` in Compose `command:`):
```yaml
log:
  level: DEBUG   # Options: TRACE | DEBUG | INFO | WARN | ERROR
  format: json   # Optional: "common" (default human text) or "json"
```
- **`DEBUG`:** Logs every dynamic config reload, router/middleware parse error, and ACME challenge step.
- **`TRACE`:** Ultra-verbose mode (use briefly when debugging deep HTTP/TLS/provider sync issues).

### 2. Smart JSON Access Logs (`accessLog` Filters & Header Redaction)
Instead of drowning in millions of `200 OK` healthcheck lines, filter `accessLog` to capture only failures, retries, and slow requests—while keeping key headers and redacting `Authorization`:
```yaml
accessLog:
  filePath: "/var/log/traefik/access.log"
  format: json
  filters:
    # Filters are OR-connected (logs if ANY condition matches):
    statusCodes: ["400-499", "500-599"]
    retryAttempts: true
    minDuration: "250ms"
  fields:
    defaultMode: keep
    headers:
      defaultMode: drop
      names:
        Host: keep
        X-Forwarded-For: keep
        Authorization: redact # Replaces secrets with "redacted"
```
> 💡 **Pro Log Trick (`OriginStatus` vs. `DownstreamStatus`):**
> In JSON access logs:
> - If `DownstreamStatus: 502` and **`OriginStatus: 0`**, **Traefik failed to reach your backend** (wrong port or wrong Docker network).
> - If `OriginStatus: 500` (or `404`), **Traefik reached your app cleanly**, and your **backend app itself** returned the error!

### 3. Internal Debug Endpoints (`api.debug` & `ping`)
Enable Go profiling/runtime metrics and the `/ping` liveness check in [`traefik-debug.yml`](./traefik-debug.yml):
```yaml
api:
  insecure: true
  dashboard: true
  debug: true            # Exposes /debug/vars and /debug/pprof/* on :8080

ping:
  entryPoint: traefik    # Exposes http://127.0.0.1:8080/ping -> 200 OK
  terminatingStatusCode: 503
```
Verify Traefik's health directly from inside the container:
```bash
docker exec traefik-debug traefik healthcheck --ping
curl -i http://127.0.0.1:8080/ping
curl -s http://127.0.0.1:8080/debug/vars | head -n 25
```

### 4. Inspect Traefik's Live Brain via REST API
Even without opening a browser, inspect all routers, services, middlewares, and exact error messages directly via JSON:
```bash
# Overall health & error counters:
curl -s http://127.0.0.1:8080/api/overview | python3 -m json.tool

# List EVERY router and look for `"status": "disabled"` + `"error"`:
curl -s http://127.0.0.1:8080/api/http/routers | python3 -m json.tool

# Full raw dynamic state across all providers:
curl -s http://127.0.0.1:8080/api/rawdata | python3 -m json.tool
```

### 5. Network, TLS & ACME Diagnostic Commands
- **Check exact interpolated Docker labels on a container:**
  ```bash
  docker inspect <container> --format '{{json .Config.Labels}}' | python3 -m json.tool
  ```
- **Verify Traefik & your app share the same Docker network (`traefik_net`):**
  ```bash
  docker network inspect traefik_net --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{"\n"}}{{end}}'
  ```
- **Test Traefik's TLS certificate directly on `127.0.0.1` (bypassing DNS & Cloudflare):**
  ```bash
  curl -kIv --resolve app.yourdomain.com:443:127.0.0.1 https://app.yourdomain.com/
  openssl s_client -connect 127.0.0.1:443 -servername app.yourdomain.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates
  ```
- **Inspect `acme.json` safely without corrupting it** *(and always test new ACME setups against Let's Encrypt **Staging CA** `acme-staging-v02` first to avoid hitting production rate limits!)*:
  ```bash
  python3 diag-inspect-acme.py ../07-letsencrypt-dns-challenge-cloudflare/acme.json
  ```

---

## 🧭 Symptom → Root Cause → Instant Fix Decoder

| Symptom | Most Likely Root Cause | Exact Fix |
|---|---|---|
| **`404 page not found`** | Container missing `traefik.enable=true`, `Host(...)` typo, wrong `entrypoints`, or `MY_DOMAIN` mismatch | Check `docker inspect` labels, run `source .env`, verify router exists in `/api/http/routers` |
| **Router turns RED** | Missing `@file` suffix on File middleware, single quotes `Host('...')`, or missing plugin | Click the Red router in Dashboard `:8080` or query `/api/http/routers` for exact error string |
| **`502 Bad Gateway`** | Wrong `loadbalancer.server.port`, app crashed, or app bound to `127.0.0.1` inside container instead of `0.0.0.0` | Check `docker logs <app>` and set `loadbalancer.server.port=<actual_port>` |
| **`504 Gateway Timeout`** | Traefik and app are on different Docker networks (or app is on multiple networks) | Connect both to `traefik_net` and add `traefik.docker.network=traefik_net` |
| **`TRAEFIK DEFAULT CERT`** | `email: your-email@example.com` unchanged, `acme.json` not `chmod 600`, bad Cloudflare token (`Zone:Read`+`DNS:Edit`), or accessed via raw IP | Check `docker logs traefik \| grep -iE "acme\|cert\|err"`, inspect `acme.json`, test with `curl --resolve` |
| **`ERR_TOO_MANY_REDIRECTS`** | Cloudflare Proxy (Orange Cloud) SSL set to `Flexible` while Traefik redirects `:80` → `:443` | Switch Cloudflare **SSL/TLS → Overview** to **`Full (Strict)`** |
| **`RateLimit` returns all `200`** | Sequential `for` loop TLS handshakes arrive slower than token bucket `average` refill rate | Fire burst over one connection (`curl ... "https://.../?[1-20]"`) or parallel `xargs -P 15` |

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2**, **`curl`**, and **`python3`** (used by `diag-inspect-acme.py`).
- Host ports **`80`**, **`443`**, and **`8080`** free, and `chmod 600 acme.json`.

> 💡 **Automated Config Sync (When Testing Staging ACME):**
> Traefik static YAML files do not expand `.env` variables directly. If testing staging ACME with [`traefik-debug.yml`](./traefik-debug.yml), set `MY_DOMAIN` and `ACME_EMAIL` in `.env` and run `../../scripts/set-env.sh` (`..\..\scripts\set-env.ps1` on Windows)—it updates `email:` inside [`traefik-debug.yml`](./traefik-debug.yml) automatically!

**1. Prepare & Start the Debug Stack + 4 Intentional Bugs**
```bash
cp -a .env.example .env
# Optional if testing staging ACME: edit MY_DOMAIN & ACME_EMAIL in .env, then run:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
chmod 600 acme.json
docker network create traefik_net || true
docker compose -f traefik-debug-docker-compose.yml up -d
docker compose -f broken-demo-docker-compose.yml up -d
```

**2. 🔍 Diagnose Bug #1 via Dashboard & REST API (`Red` Router)**
- Open **`http://127.0.0.1:8080/dashboard/`** → **HTTP → Routers** and click **`broken-red@docker`**.
- Or query the REST API directly from terminal:
  ```bash
  curl -s http://127.0.0.1:8080/api/http/routers | python3 -m json.tool | grep -A 5 "broken-red"
  ```
  You will see the exact error: `middleware "does-not-exist@docker" does not exist`.

**3. Diagnose Bug #2 (`502` Wrong Port), Bug #3 (`404` Missing Enable), & Bug #4 (`isolated_net`)**
Test each broken service:
```bash
# Bug #2: Wrong port (9999 instead of 80) -> 502 Bad Gateway
./diag-test-routing.sh 127.0.0.1 badport.example.com
# Windows PowerShell: .\diag-test-routing.ps1 -ServerIp 127.0.0.1 -Domain badport.example.com

# Bug #3: Missing traefik.enable=true -> 404 page not found
curl -i -H "Host: missing.example.com" http://127.0.0.1

# Bug #4: App stuck on isolated_net (not traefik_net) -> timeout / 504 / unreachable!
curl -i --max-time 5 -H "Host: isolated.example.com" http://127.0.0.1
```

**4. Inspect Filtered JSON Access Logs, `ping`, `/debug/vars` & `traefik_net`**
```bash
# View 4xx/5xx JSON access logs (notice OriginStatus vs DownstreamStatus!):
docker exec traefik-debug tail -n 10 /var/log/traefik/access.log

# View Traefik DEBUG startup/sync logs:
docker logs --tail 30 traefik-debug

# Verify which containers actually joined traefik_net (notice broken-504-app is MISSING!):
docker network inspect traefik_net --format '{{range .Containers}}{{.Name}} {{end}}'

# Test Traefik's built-in /ping & debug runtime metrics:
curl -i http://127.0.0.1:8080/ping
docker exec traefik-debug traefik healthcheck --ping
```
*(Challenge: Fix all 4 bugs in `broken-demo-docker-compose.yml`—remove `does-not-exist`, change `9999` → `80`, add `traefik.enable=true`, and remove `networks: [isolated_net]`—then re-run `up -d` and watch every route return `200 OK`!)*

**5. Inspect `acme.json` Certificates Safely**
```bash
python3 diag-inspect-acme.py ../07-letsencrypt-dns-challenge-cloudflare/acme.json
```

**6. Teardown**
```bash
docker compose -f broken-demo-docker-compose.yml down
docker compose -f traefik-debug-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik-debug.yml`](./traefik-debug.yml) — Static config with `DEBUG` logs, filtered JSON `accessLog`, `api.debug`, & `ping`
- 🐳 [`traefik-debug-docker-compose.yml`](./traefik-debug-docker-compose.yml) — Traefik v3.8.2 debug container
- 🐳 [`broken-demo-docker-compose.yml`](./broken-demo-docker-compose.yml) — Practice stack with 4 intentional real-world bugs (`Red`, `502`, `404`, `504`)
- 🐍 [`diag-inspect-acme.py`](./diag-inspect-acme.py) — Python script to read ACME certs safely
- 📜 [`diag-test-routing.sh`](./diag-test-routing.sh) — Bash script to test container routing
- 📜 [`diag-test-routing.ps1`](./diag-test-routing.ps1) — PowerShell script equivalent
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Logs Configuration](https://doc.traefik.io/traefik/observability/logs/)
- [HTTP Access Logs Reference](https://doc.traefik.io/traefik/observability/access-logs/)
- [Dashboard & Internal API (`api.debug` & `pprof`)](https://doc.traefik.io/traefik/operations/dashboard/)
- [REST API Endpoints](https://doc.traefik.io/traefik/operations/api/)
- [Ping Health Check Endpoint](https://doc.traefik.io/traefik/operations/ping/)

---

[⬅️ Chapter 09 — Advanced Config](../09-advanced-configuration/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 11 — Master Cheat Sheet](../11-quick-reference-and-cheat-sheet/README.md)
