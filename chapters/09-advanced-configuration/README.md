# ⚙️ Chapter 09 — Advanced Configuration & Security

Hardening Traefik for strict security compliance (A+ on SSL Labs), implementing **Rate Limiting** to prevent DDoS/brute forcing, and adding **Health Checks** for backend resiliency.


---

## 👶 Beginner's Explanation (ELI5)
> *The bouncer gets an upgrade. Now they drop anyone who tries to scan the building too fast (**Rate Limiting**), check if rooms are on fire before sending people there (**Health Checks**), and enforce strict security protocols (**TLS 1.3**).*

## 💡 Why do we need this?
> To protect your apps from script kiddies, DDoS attacks, and to get an A+ rating on corporate security audits like SSL Labs.

---

## 🖼️ Architecture Diagram

![Advanced Security and Shield Architecture](../../images/traefik_advanced_security.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ Security & Resiliency Pipeline

```
[ Inbound Request ]
        │
┌───────▼────────┐
│ TLS Middleware │ ──▶ Enforces TLS 1.3 / Strict Ciphers / ALPN
└───────┬────────┘
        │
┌───────▼────────┐
│  Rate Limiter  │ ──▶ Drops traffic if > 100 requests / second (429 Too Many Requests)
└───────┬────────┘
        │
┌───────▼────────┐
│ Backend Health │ ──▶ Traefik continuously polls `/ping`.
│    Checker     │     If Backend A is dead, routes 100% traffic to Backend B.
└───────┬────────┘
        │
┌───────▼────────┐
│  Backend App   │
└────────────────┘
```

---

## ⚙️ Configuration Setup

### 1. Hardened TLS Profile (`dynamic-tls-and-headers.yml`)
```yaml
tls:
  options:
    default:
      minVersion: VersionTLS12
      cipherSuites:
        - TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256
        - TLS_ECDHE_RSA_WITH_AES_256_GCM_SHA384
```

### 2. Security Headers Middleware
```yaml
http:
  middlewares:
    security-headers:
      headers:
        stsSeconds: 31536000
        stsIncludeSubdomains: true
        contentTypeNosniff: true
        browserXssFilter: true
```

### 3. Rate Limiting & Active Health Checks (`Container Labels`)
Rate limiting shields endpoints against spikes/brute-force attacks (`429 Too Many Requests`), while active **Health Checks** and **Sticky Cookies** keep multi-replica backends resilient ([`healthcheck-app-docker-compose.yml`](./healthcheck-app-docker-compose.yml)):
```yaml
labels:
  # Rate Limiting
  - "traefik.http.middlewares.my-rate-limit.ratelimit.average=100"
  - "traefik.http.middlewares.my-rate-limit.ratelimit.burst=50"
  - "traefik.http.routers.my-app.middlewares=my-rate-limit"

  # Sticky Sessions + Active Health Checks (on Services)
  - "traefik.http.services.backend-app.loadbalancer.sticky.cookie=true"
  - "traefik.http.services.backend-app.loadbalancer.healthcheck.path=/health"
  - "traefik.http.services.backend-app.loadbalancer.healthcheck.interval=10s"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Local testing (`curl -sk --resolve ...`):** Works locally with **Docker & Docker Compose v2**, ports **`80`**, **`443`**, **`8080`** free, and `chmod 600 acme.json`.
- **For real Let's Encrypt certs on a public server:** Set `MY_DOMAIN` + `CF_DNS_API_TOKEN` in `.env`, add a Cloudflare wildcard `A` (`*`) record to your VPS IP, and replace `your-email@example.com` in [`traefik.yml`](./traefik.yml).

> ⚠️ **Don't Forget — Update Domain Name & Email Before Starting:**
> 1. **Domain Name in `.env`:** Change `MY_DOMAIN=example.com` to your real domain (and set Cloudflare credentials if using DNS-01).
> 2. **Email in [`traefik.yml`](./traefik.yml):** Let's Encrypt rejects `@example.com` — update `email`:
> ```yaml
> certificatesResolvers:
>   lets-encr:
>     acme:
>       email: your-email@example.com   # <-- Replace with your REAL email!
> ```

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
# Edit .env (set MY_DOMAIN) and traefik.yml (replace your-email@example.com)
chmod 600 acme.json
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f ratelimit-app-docker-compose.yml up -d
```

**2. Test the Rate Limiter**
Bombard the HTTPS app rapidly (the router in `ratelimit-app-docker-compose.yml` uses `api.$MY_DOMAIN` on `websecure`, with `average: 5` req/s and `burst: 5`). Run `source .env` first so `${MY_DOMAIN}` automatically matches whatever domain you set in `.env`, and use `curl` URL globbing (`?[1-20]`) to reuse a single TLS connection:
```bash
source .env
curl -sk -o /dev/null -w "%{http_code}\n" --resolve "api.${MY_DOMAIN}:443:127.0.0.1" "https://api.${MY_DOMAIN}:443/?[1-20]"
```
*(Why not a slow sequential `for` loop? Each separate `curl -sk` command spends ~40–60ms doing a brand-new TLS handshake, which can arrive slower than Traefik refills tokens if `average` is high! Parallel `xargs -P 15` or `curl` `?[1-20]` connection reuse avoids handshake delay.)*

**Output Expectation:** The first ~5–8 requests will return `200`. Immediately after bursting past the limit, Traefik will return `429` (`Too Many Requests`), proving your rate-limiting shield is active!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Middlewares**, inspect both the Docker-defined middlewares (`api-ratelimit@docker`, `sec-headers@docker`) and the File-provider middlewares (`security-headers@file`, `global-ratelimit@file`, `internal-ip-allowlist@file`).
- Click **`api-service@docker`** under **HTTP → Routers** to verify the chained middleware order (`api-ratelimit`, `sec-headers`).

**4. Teardown**
```bash
docker compose -f ratelimit-app-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Base static config
- 📄 [`dynamic-tls-and-headers.yml`](./dynamic-tls-and-headers.yml) — Dynamic definitions for TLS and Security Headers
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml)
- 🐳 [`ratelimit-app-docker-compose.yml`](./ratelimit-app-docker-compose.yml) — Tests rate limiting (HTTP 429)
- 🐳 [`healthcheck-app-docker-compose.yml`](./healthcheck-app-docker-compose.yml) — Tests backend resiliency
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [TLS Options, Versions & Cipher Suites](https://doc.traefik.io/traefik/https/tls/)
- [Security Headers Middleware](https://doc.traefik.io/traefik/middlewares/http/headers/)
- [RateLimit Middleware](https://doc.traefik.io/traefik/middlewares/http/ratelimit/)
- [Active Service Health Checks](https://doc.traefik.io/traefik/routing/services/)

---

[⬅️ Chapter 08 — Production Stack](../08-production-ready-stack/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 10 — Troubleshooting](../10-troubleshooting-and-diagnostics/README.md)