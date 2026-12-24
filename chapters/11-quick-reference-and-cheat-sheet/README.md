# ⚡ Chapter 11 — Quick Reference & Master Cheat Sheet

A comprehensive collection of Traefik's most used rules, boilerplates, and middleware configurations.


---

## 👶 Beginner's Explanation (ELI5)
> *A quick-reference **pocket guide** for everything you've learned. Like a dictionary for Traefik code.*

## 💡 Why do we need this?
> Because no one remembers exact YAML syntax for everything. You will copy and paste from this folder constantly.

---

## 🖼️ Architecture Diagram

![Docker Labels Cheat Sheet Diagram](../../images/traefik_cheat_sheet.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ The Docker Label Anatomy

```
traefik . http . routers . my-app . rule = Host(`app.com`)
   │        │       │         │       │          │
 (Core) (Protocol) (Type)   (Name) (Property)  (Value)
```

---

## ⚙️ Rule Syntax Cheat Sheet (Traefik v3)

| Match Type | Label Syntax | Example |
|------------|--------------|---------|
| **Domain** | ``Host(`app.com`)`` | Match exact domain |
| **Subdomains** | ``HostRegexp(`^[a-z]+\.app\.com$`)`` | Match regex domains (Go regex) |
| **Path** | ``Path(`/api`)`` | Exact path match `/api` |
| **Path Prefix** | ``PathPrefix(`/api`)`` | Matches `/api`, `/api/v1`, etc. |
| **Headers** | ``Header(`X-API-Key`, `123`)`` | Matches specific request headers |
| **Multiple Rules** | ``Host(`app.com`) && PathPrefix(`/api`)`` | AND logic combination |

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **For the Local Demo Stack below (100% offline, no domain needed):** Requires **Docker & Docker Compose v2**, **`curl`**, `traefik_net`, and free host ports **`80`** & **`8080`**.
- **When copying the Production Templates (`traefik-production-template.yml` + `docker-compose.template.yml`) to a real server:** Requires a domain DNS `A` record, open ports `80`/`443`, `chmod 600 acme.json`, Cloudflare DNS token, and your real email address.

> 💡 **Automated Config Sync When Deploying Production Templates:**
> Edit **only `.env`** (`MY_DOMAIN` and `ACME_EMAIL`) and run `../../scripts/set-env.sh` (`..\..\scripts\set-env.ps1` on Windows)—it automatically writes `ACME_EMAIL` into [`traefik-production-template.yml`](./traefik-production-template.yml) without manual YAML editing!

**1. Start the Cheat-Sheet Library Demo Stack**
This local lab mounts [`common-middlewares.yml`](./common-middlewares.yml) directly into Traefik and attaches its reusable `@file` middlewares (`mw-security-headers`, `mw-compress`, `mw-retry`, `mw-rate-limit-strict`) to two `whoami` apps:
```bash
cp -a .env.example .env
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f apps-docker-compose.yml up -d
```

**2. Test Security Headers (`mw-security-headers@file`) & Compression (`mw-compress@file`)**
```bash
source .env
curl -i -H "Host: app.${MY_DOMAIN}" -H "Accept-Encoding: br, gzip" http://127.0.0.1
```
**Output Expectation:** You will see `200 OK` along with the injected security headers (`X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `X-XSS-Protection: 1; mode=block`, `Referrer-Policy: strict-origin-when-cross-origin`, and `Strict-Transport-Security`).

**3. Test Strict Rate Limiting (`mw-rate-limit-strict@file` — 5 req/s, burst 3)**
```bash
curl -s -o /dev/null -w "%{http_code}\n" -H "Host: strict.${MY_DOMAIN}" "http://127.0.0.1/?[1-12]"
```
**Output Expectation:** The first ~3–5 requests return **`200`**, and the remaining requests immediately return **`429`** (`Too Many Requests`).

**4. 🔍 Inspect All 7 Reusable Middlewares in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Middlewares**, verify all 7 reusable middlewares from [`common-middlewares.yml`](./common-middlewares.yml) are loaded in **Green** (`mw-security-headers@file`, `mw-rate-limit-standard@file`, `mw-rate-limit-strict@file`, `mw-compress@file`, `mw-internal-only@file`, `mw-retry@file`, `mw-buffering@file`).
- Under **HTTP → Routers**, click **`demo-app@docker`** and **`demo-strict@docker`** to inspect their attached `@file` middleware chains.

**5. Teardown**
```bash
docker compose -f apps-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

### Reusing the Production Templates on a Live VPS
Keep [`CHEAT_SHEET.md`](./CHEAT_SHEET.md) open when writing a new `docker-compose.yml`. When copying [`traefik-production-template.yml`](./traefik-production-template.yml) and [`docker-compose.template.yml`](./docker-compose.template.yml) into a new production project, initialize:
```bash
cp -a .env.example .env
# Set MY_DOMAIN & ACME_EMAIL in .env, then sync traefik-production-template.yml:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
touch acme.json && chmod 600 acme.json
mkdir -p dynamic_conf
cp common-middlewares.yml dynamic_conf/
docker network create traefik_net || true
```

---

## 📁 Included Offline Example Stacks

- 📄 [`CHEAT_SHEET.md`](./CHEAT_SHEET.md) — Comprehensive offline label and syntax reference
- 📄 [`traefik.yml`](./traefik.yml) — Local demo static config loading `common-middlewares.yml`
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) & [`apps-docker-compose.yml`](./apps-docker-compose.yml) — Runnable offline demo testing the middleware library
- 📄 [`traefik-production-template.yml`](./traefik-production-template.yml) — Production-ready `traefik.yml` boilerplate
- 📄 [`common-middlewares.yml`](./common-middlewares.yml) — Reusable middlewares (security, compress, rateLimit, retry, buffering)
- 🐳 [`docker-compose.template.yml`](./docker-compose.template.yml) — Copy-paste template for new apps
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Routers & Rule Syntax](https://doc.traefik.io/traefik/routing/routers/)
- [HTTP Middlewares Reference](https://doc.traefik.io/traefik/middlewares/overview/)
- [Configuration Providers Overview](https://doc.traefik.io/traefik/providers/overview/)

---

[⬅️ Chapter 10 — Troubleshooting](../10-troubleshooting-and-diagnostics/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 12 — TCP/UDP Routing](../12-tcp-udp-routing/README.md)