# 🌍 Chapter 25 — Traefik Ecosystem Power-Ups & Top 20 GitHub Patterns

When you explore the **top Traefik repositories on GitHub** (`awesome-traefik`, homelab stacks, and top community plugins), you'll discover six battle-tested ecosystem patterns beyond Traefik core. This chapter brings **every single one** into one place—explained simply for beginners, with ready-to-run Compose files!

---

## 👶 Beginner's Explanation (ELI5)
> - **ForwardedHeaders / Real-IP:** *Your VIP bouncer passes along the guest's real ID card from the airport shuttle (`Cloudflare / Load Balancer`) instead of writing down the shuttle driver's name in the logbook.*
> - **Traefik Certs Dumper:** *Traefik locks all SSL certificates inside a vault (`acme.json`). A helper clerk copies out normal `.crt` and `.key` files whenever an old-school app (like a mail or MQTT server) needs them.*
> - **Tinyauth / OIDC Plugin:** *Instead of building a huge security headquarters (`Authelia`), you put a tiny lightweight login booth right in front of your apps—or let Traefik verify OpenID tokens itself.*
> - **Sablier (Scale-to-Zero):** *Turns off lights and air-conditioning in unused rooms to save electricity, then turns them back on the instant someone knocks on the door.*
> - **Traefik-Kop (Multi-Host):** *Lets one main receptionist manage rooms located across **two or three different buildings (VPS / servers)** without needing Kubernetes or Swarm.*

---

## 🖼️ Architecture Diagram

![Traefik Ecosystem Power-Ups](../../images/traefik_ecosystem_powerups.jpg)
> **Diagram Explanation:** The 6 major open-source ecosystem patterns across the top 20 Traefik GitHub repositories—Trusted Real-IP (`forwardedHeaders`/`proxyProtocol`), `traefik-certs-dumper`, `Tinyauth`/`OIDC`, `Sablier` scale-to-zero, `traefik-kop` multi-node Redis discovery, and top edge plugins (`GeoBlock`, `Fail2ban`, `Coraza/ModSecurity`, `Souin`, `Maintenance`).

---

## 🧩 1. Trusted Real Client IP (`forwardedHeaders` & `proxyProtocol`)

If you put **Cloudflare**, **AWS ALB/NLB**, **HAProxy**, or a **VPS tunnel** in front of Traefik, Traefik normally sees the **proxy's IP** instead of the visitor's real IP—which breaks `ipAllowList`, `rateLimit`, CrowdSec bans, and `accessLog` analytics.

### Native Traefik v3 Static Fix (`traefik.yml`)
```yaml
entryPoints:
  web:
    address: ":80"
    forwardedHeaders:
      # NEVER set insecure: true in production (clients could spoof X-Forwarded-For!)
      trustedIPs:
        - "127.0.0.1/32"
        - "172.16.0.0/12"   # Docker bridge subnets
        - "173.245.48.0/20" # Trusted Cloudflare / LB CIDRs
    proxyProtocol:
      trustedIPs:
        - "10.0.0.0/8"      # L4 TCP load balancers using PROXY Protocol v1/v2
```
*(Behind Cloudflare specifically, many GitHub repos also pair this with `Desuuuu/traefik-cloudflare-plugin` so Traefik automatically restricts ingress to official Cloudflare IPs and reads `CF-Connecting-IP`.)*

---

## 🧩 2. Extracting Certificates from `acme.json` (`ldez/traefik-certs-dumper`)

Traefik stores Let's Encrypt certificates inside `acme.json` (Chapters 05 & 07). Legacy non-HTTP services—such as **Postfix/Dovecot mail servers, Mosquitto MQTT, MinIO, or Coturn**—need standard `.crt` and `.key` files instead.

[`certs-dumper-docker-compose.yml`](./certs-dumper-docker-compose.yml) mounts your `acme.json` read-only (`:ro`) and exports individual files automatically *(update `../05-letsencrypt-http-challenge/acme.json` inside it if your `acme.json` came from Chapter 07 or 08)*:
```bash
docker compose -f certs-dumper-docker-compose.yml up -d
# Output appears inside ./dumped-certs/<domain>/certificate.crt & privatekey.key
```
> ⚠️ Notice `--version v3`! Always pass `--version v3` when dumping Traefik v3 `acme.json` files.

---

## 🧩 3. Lightweight Auth & Native OIDC (`Tinyauth` & `traefik-oidc-auth`)

In [Chapter 14](../14-sso-forwardauth-authelia/README.md), we built a full enterprise SSO portal with **Authelia**. If you want something much lighter:
- **Option A — Tinyauth ([`tinyauth-docker-compose.yml`](./tinyauth-docker-compose.yml)):** A single tiny container (`ghcr.io/tinyauthapp/tinyauth:v5`) with zero external database, protecting apps via Traefik's `forwardAuth` middleware (`/api/auth/traefik`). Before booting it, set `TINYAUTH_USER` in `.env` with a real bcrypt hash (`htpasswd -nbB admin 'password'` or `docker run --rm httpd:alpine htpasswd -nbB admin 'password'`).
- **Option B — Native OIDC Plugin (`sevensolutions/traefik-oidc-auth` or `lukaszraczylo/traefikoidc`):** Traefik itself verifies **Keycloak / Authentik / Google / Entra ID** OIDC logins directly via a middleware plugin—no extra ForwardAuth container needed!

```yaml
# traefik.yml (Static)
experimental:
  plugins:
    traefik-oidc-auth:
      moduleName: "github.com/sevensolutions/traefik-oidc-auth"
      version: "v0.25.1"
```

---

## 🧩 4. Scale-to-Zero / On-Demand Containers (`sablierapp/sablier`)

Have heavy containers (e.g., Grafana, Gitea, AI tools) sitting idle on a small VPS? **Sablier** stops idle containers automatically and starts them when a user visits the URL ([`sablier-docker-compose.yml`](./sablier-docker-compose.yml))!

Key Traefik v3.6+ / v3.8 feature:
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.docker.allownonrunning=true"  # Keeps the route active even while stopped!
  - "sablier.enable=true"
  - "sablier.group=sleepy-group"
```
When a visitor opens `http://sleep.example.com`, Sablier shows a clean **waiting screen**, boots the container in a few seconds, and seamlessly reloads into the app.

---

## 🧩 5. Multi-Host Docker Discovery (`jittering/traefik-kop`)

Running containers across **2 or more separate VPS / homelab servers** without Swarm or Kubernetes?
1. On **Server A (Central Proxy)**, run Redis + Traefik with `providers.redis` ([`kop-central-docker-compose.yml`](./kop-central-docker-compose.yml)).
2. On **Server B (Remote App Server)**, run `ghcr.io/jittering/traefik-kop` ([`kop-remote-docker-compose.yml`](./kop-remote-docker-compose.yml)) pointing to `REDIS_ADDR` and `BIND_IP`.
`traefik-kop` reads Server B's `traefik.*` container labels and pushes them to Redis so Server A's Traefik routes traffic directly across the LAN/VPN!

---

## 🧩 6. Top Edge Middleware Plugins (Drop-In YAML Reference)

Declare any of these popular community plugins in `traefik.yml` under `experimental.plugins`, then attach them via `dynamic_conf/*.yml`:

| Plugin & GitHub Repo | Purpose | Static (`moduleName`) + Dynamic Middleware Highlight |
|---|---|---|
| **GeoBlock** (`PascalMinder/geoblock`) | Country allow/deny via IP geolocation | `defaultAction: deny`, `countries: ["US", "IN"]`, `allowLocal: true` |
| **Fail2ban** (`tomMoulard/fail2ban`) | Ban brute-force IPs automatically on 4xx bursts | `rules: { bantime: "3h", findtime: "10m", maxretry: 4 }` |
| **OWASP WAF** (`acouvreur/traefik-modsecurity-plugin` or `corazawaf/coraza`) | Block SQLi / XSS / OWASP attacks at proxy edge | Inspects bodies/queries against OWASP Core Rule Set |
| **HTTP Cache** (`darkweak/souin`) | RFC-compliant reverse-proxy caching for speed | `default_cache: { ttl: "30s" }` (adds `Cache-Status` header) |
| **Maintenance Page** (`programic/traefik-maintenance-plugin`) | Show friendly 503 during deploys while bypassing admin IPs | Polls maintenance trigger while allowing office IP bypass |

---

## 🏆 Audit: How Top 20 Traefik GitHub Repos Map to This Course

| # | Popular GitHub Repository | Core Pattern / Component | Covered In This Repo |
|---|---|---|---|
| 1 | `traefik/traefik` | Core v3.8 proxy, EntryPoints, Routers, Middlewares, Services, TLS, Observability | [Ch 00–24](../../README.md) |
| 2 | `traefik/whoami` | Request/header echo test container | Used throughout [Ch 01–25](../01-docker-routing/README.md) |
| 3 | `lfache/awesome-traefik` | Curated community plugins & deployment patterns | [Ch 00](../00-what-is-traefik/README.md), [Ch 24](../24-cors-errorpages-and-cli-patterns/README.md), Ch 25 |
| 4 | `SimpleHomelab/Docker-Traefik` | Production stack + CrowdSec + SSO + Socket Proxy | [Ch 08](../08-production-ready-stack/README.md), [Ch 14](../14-sso-forwardauth-authelia/README.md), [Ch 16](../16-plugins-and-crowdsec/README.md), [Ch 20](../20-resilience-failover-spiffe-and-security/README.md) |
| 5 | `htpcBeginner/docker-traefik` | Real-IP `forwardedHeaders`, middleware chains, Auth, Socket Proxy | [Ch 09](../09-advanced-configuration/README.md), **Ch 25** |
| 6 | `wollomatic/simple-traefik` | Minimal secure Traefik v3 + ACME + Socket Proxy | [Ch 05](../05-letsencrypt-http-challenge/README.md), [Ch 20](../20-resilience-failover-spiffe-and-security/README.md) |
| 7 | `tunayev/traefik-docker-compose-starter` | Clean Compose v2 starter template | [Ch 01](../01-docker-routing/README.md), [Ch 08](../08-production-ready-stack/README.md) |
| 8 | `gh640/traefik-examples` | Multi-service routing, self-signed TLS, ACME | [Ch 01](../01-docker-routing/README.md), [Ch 15](../15-custom-ssl-and-mtls/README.md) |
| 9 | `tecnativa/docker-socket-proxy` | Read-only Docker daemon socket proxy | [Ch 20](../20-resilience-failover-spiffe-and-security/README.md) |
| 10 | `maxlerebourg/crowdsec-bouncer-traefik-plugin` | CrowdSec LAPI threat blocking + AppSec WAF | [Ch 16](../16-plugins-and-crowdsec/README.md) |
| 11 | `ldez/traefik-certs-dumper` | Extract `.crt`/`.key` from `acme.json` automatically | **Ch 25** (`certs-dumper-docker-compose.yml`) |
| 12 | `sablierapp/sablier` + `sablier-traefik-plugin` | Scale-to-zero idle containers (`allownonrunning=true`) | **Ch 25** (`sablier-docker-compose.yml`) |
| 13 | `tinyauthapp/tinyauth` | Ultra-lightweight ForwardAuth SSO login gate | **Ch 25** (`tinyauth-docker-compose.yml`) |
| 14 | `oauth2-proxy/oauth2-proxy` / `ItalyPaleAle/traefik-forward-auth` | OAuth2/OIDC ForwardAuth gate (Google/GitHub/Entra) | [Ch 14](../14-sso-forwardauth-authelia/README.md) + **Ch 25** |
| 15 | `sevensolutions/traefik-oidc-auth` / `lukaszraczylo/traefikoidc` | Native Traefik OIDC Relying Party plugin | **Ch 25** (Section 3) |
| 16 | `jittering/traefik-kop` | Multi-host Docker-to-Redis discovery | **Ch 25** (`kop-*-docker-compose.yml`) |
| 17 | `Desuuuu/traefik-cloudflare-plugin` | Restore `CF-Connecting-IP` & restrict Cloudflare CIDRs | **Ch 25** (Section 1) |
| 18 | `PascalMinder/geoblock` / `tomMoulard/fail2ban` | Country GeoIP filtering & native Fail2ban IP bans | **Ch 25** (Section 6) |
| 19 | `acouvreur/traefik-modsecurity-plugin` / `corazawaf/coraza` | ModSecurity / Coraza OWASP WAF inside Traefik | **Ch 25** (Section 6) |
| 20 | `darkweak/souin` (+ `programic/traefik-maintenance-plugin`) | RFC HTTP response caching + 503 maintenance windows | **Ch 25** (Section 6) |

---

## 🚀 Demo Time: Test Trusted Real-IP Preservation Locally

### Prerequisites (Before Starting)
- **Core Real-IP Lab (`traefik-docker-compose.yml` + `apps-docker-compose.yml`):** 100% local—requires **Docker & Docker Compose v2**, **`curl`**, and free ports **`80`** & **`8080`**.
- **Optional Companion Blueprints:** `sablier` requires internet on first start to pull `sablier-traefik-plugin`; `certs-dumper` requires a populated `acme.json` from Chapter 05/07; `traefik-kop` connects across two Docker hosts via Redis port `6379`.

The core `traefik-docker-compose.yml` + `apps-docker-compose.yml` stack demonstrates how `forwardedHeaders.trustedIPs` lets an upstream CDN/proxy pass the real client IP cleanly to `ipAllowList` and `whoami`:

**1. Start Traefik + `realip-demo` App**
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f apps-docker-compose.yml up -d
```

**2. Test Trusted IP Forwarding vs. Blocked IP**
```bash
source .env

# Allowed: Spoofed CDN/Proxy header from trusted local/Docker range matching 203.0.113.0/24 in trusted-office-only:
curl -i -H "Host: realip.${MY_DOMAIN}" -H "X-Forwarded-For: 203.0.113.50" http://127.0.0.1

# Denied (403 Forbidden): Upstream passes an untrusted external IP (198.51.100.99):
curl -i -H "Host: realip.${MY_DOMAIN}" -H "X-Forwarded-For: 198.51.100.99" http://127.0.0.1
```
**Output Expectation:**
- The first request returns **`200 OK`** and `whoami` shows `X-Forwarded-For: 203.0.113.50`!
- The second request returns **`403 Forbidden`** because `trusted-office-only@file` evaluated the **real forwarded visitor IP** (`198.51.100.99`) instead of `127.0.0.1`!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers**, click **`realip-demo@docker`** to inspect `trusted-office-only@file` (`ipAllowList` + `ipStrategy.depth: 1`).

**4. Teardown**
```bash
docker compose -f apps-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Stacks & Blueprints

- 📄 [`traefik.yml`](./traefik.yml) — Static config with `forwardedHeaders.trustedIPs` & `proxyProtocol.trustedIPs`
- 📄 [`dynamic-trusted-headers.yml`](./dynamic-trusted-headers.yml) — `ipAllowList` middleware using `ipStrategy.depth: 1`
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) & [`apps-docker-compose.yml`](./apps-docker-compose.yml) — Runnable Real-IP local lab
- 🐳 [`certs-dumper-docker-compose.yml`](./certs-dumper-docker-compose.yml) — `ldez/traefik-certs-dumper` (`--version v3`) blueprint
- 🐳 [`tinyauth-docker-compose.yml`](./tinyauth-docker-compose.yml) — `tinyauth` lightweight ForwardAuth blueprint
- 🐳 [`sablier-docker-compose.yml`](./sablier-docker-compose.yml) — `sablier` scale-to-zero (`allownonrunning=true`) blueprint
- 🐳 [`kop-central-docker-compose.yml`](./kop-central-docker-compose.yml) & [`kop-remote-docker-compose.yml`](./kop-remote-docker-compose.yml) — `traefik-kop` + Redis multi-host blueprint
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [EntryPoints (forwardedHeaders & proxyProtocol)](https://doc.traefik.io/traefik/routing/entrypoints/)
- [Docker Provider (allowNonRunning)](https://doc.traefik.io/traefik/providers/docker/)
- [Redis KV Provider](https://doc.traefik.io/traefik/providers/redis/)
- [ForwardAuth & Plugins Reference](https://doc.traefik.io/traefik/middlewares/http/forwardauth/)

---

[⬅️ Chapter 24 — Web Middlewares & CLI Patterns](../24-cors-errorpages-and-cli-patterns/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 26 — Traefik Plugins Deep Dive](../26-traefik-plugins-deep-dive/README.md)
