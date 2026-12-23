# 📊 Chapter 08 — Production-Ready Stack & Secure Dashboard

This chapter pulls everything together into a **unified production stack**. We will deploy Traefik with HTTP-to-HTTPS redirection, Cloudflare DNS-01 wildcard certificates, and secure the built-in **Traefik Dashboard** behind a BasicAuth middleware.


---

## 👶 Beginner's Explanation (ELI5)
> *This is putting everything together into a **fully operational fortress**. We have the receptionist, the bouncer, the ID badges, and all the rooms configured perfectly.*

## 💡 Why do we need this?
> This is the exact boilerplate template you would deploy to a live virtual private server (VPS) on the internet to host your actual applications securely.

---

## 🖼️ Architecture Diagram

![Production Ready Stack Architecture](../../images/traefik_production_stack.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ Production Architecture Flow

```
[ Public Request: https://app.example.com ]
                  │
          ┌───────▼───────┐
          │ Traefik Proxy │ (Handles Wildcard SSL `*.example.com`)
          └───────┬───────┘
                  │
         (Matches Host rules)
         /        │         \
        /         │          \
       ▼          ▼           ▼
[ App 1 ]      [ App 2 ]   [ Traefik Dashboard ]
                            (Protected by BasicAuth)
```

---

## ⚙️ Traefik Dashboard: Modes, Features & Security

Traefik v3.8 includes a modern **React-based Web UI** (introduced in v3.5) and a dedicated **Certificates View** (introduced in v3.7) served by the built-in `api@internal` service.

### 1. Insecure Mode vs. Secure Production Mode

| Mode | Static Config (`traefik.yml`) | Access URL | When to Use |
|---|---|---|---|
| **Insecure (Dev)** | `api.dashboard: true`<br>`api.insecure: true` | `http://<IP>:8080/dashboard/` | Local lab / testing only — **no auth or TLS**! |
| **Secure (Prod)** | `api.dashboard: true`<br>`api.insecure: false` | `https://traefik.yourdomain.com/dashboard/` | Production — routed via `api@internal` with TLS + BasicAuth / IP AllowList |

### 2. Enable the Secure Dashboard (`traefik.yml`)
Disable `insecure` mode so port `8080` is **not** exposed publicly:

```yaml
api:
  dashboard: true
  insecure: false
  debug: false # Set true only temporarily for /debug/pprof and /debug/vars
```

### 3. Route & Protect `api@internal` (`traefik-docker-compose.yml`)
Create a dynamic router pointing to `api@internal` behind HTTPS and BasicAuth:

```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.dashboard.rule=Host(`traefik.$MY_DOMAIN`)"
  - "traefik.http.routers.dashboard.service=api@internal"
  - "traefik.http.routers.dashboard.entrypoints=websecure"
  - "traefik.http.routers.dashboard.tls.certresolver=lets-encr"
  - "traefik.http.routers.dashboard.middlewares=dashboard-auth"
  - "traefik.http.middlewares.dashboard-auth.basicauth.usersfile=/users_credentials"
```

Generate your own password file before deploying *(matches the pre-included `users_credentials` demo password `password` — change `'password'` to your own strong password on a live server)*:
```bash
htpasswd -Bbn admin 'password' > users_credentials
# Or using Docker without installing apache2-utils:
docker run --rm httpd:alpine htpasswd -Bbn admin 'password' > users_credentials
```

> ⚠️ **Important URL & Path Notes:**
> - With a dedicated subdomain (`Host(\`traefik.$MY_DOMAIN\`)`), visiting `https://traefik.yourdomain.com` automatically redirects `/` to `/dashboard/` and serves `/api/*`.
> - If you want to host the dashboard under a **subpath** (e.g., `https://example.com/traefik`), use Traefik's `api.basePath: "/traefik"` (requires `insecure: false`) and match `Host(\`example.com\`) && PathPrefix(\`/traefik\`)`.
> - If you route by path without `basePath` (``PathPrefix(`/api`) || PathPrefix(`/dashboard`)``), you **must** include the trailing slash (`/dashboard/`), as `/dashboard` without `/` returns `404`.

### 4. Hardening Beyond BasicAuth (Recommended Options)
- **Add IP AllowList:** Chain `ipAllowList` before `basicAuth` (`middlewares=dashboard-ip,dashboard-auth`) so only your VPN/LAN IPs can reach the login prompt.
- **Zero Public Exposure (SSH Tunnel):** Keep `api.insecure: true` bound only to localhost (`"127.0.0.1:8080:8080"` in Compose) and open it via `ssh -L 8080:127.0.0.1:8080 user@your-vps`.
- **SSO / 2FA:** Protect `api@internal` with Authelia ForwardAuth (see [Chapter 14](../14-sso-forwardauth-authelia/README.md)).
- **Behind Cloudflare Proxy ("Orange Cloud"):** Always set Cloudflare SSL/TLS mode to **Full (Strict)** (avoiding redirect loops) and uncomment `forwardedHeaders.trustedIPs` in [`traefik.yml`](./traefik.yml) so `ipAllowList`, `rateLimit`, and `accessLog` record real visitor IPs.

### 5. What's Inside the Traefik v3.8 Dashboard?
- **Overview:** Active EntryPoints (`:80`, `:443`), provider health, and HTTP/TCP/UDP summary cards.
- **HTTP / TCP / UDP Views:** Inspect every router rule, priority, attached middleware chain, and backend server health—with **Green** (healthy), **Yellow** (warning), and **Red** (error + exact reason) badges.
- **Certificates View:** Inspect active TLS certificates, SANs, and expiration dates (added in Traefik v3.7+).
- **REST API Endpoints:** Query live state directly via `/api/overview`, `/api/http/routers`, `/api/http/services`, and `/api/http/middlewares`.

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
1. **Add a Wildcard `A` Record in Cloudflare DNS:**
   - Traefik's `dnsChallenge` (`provider: cloudflare`) only creates a **temporary `_acme-challenge` TXT record** for Let's Encrypt validation—it does **not** automatically create `A` or `CNAME` records (`traefik.yourdomain.com`, `whoami.yourdomain.com`, etc.).
   - In **Cloudflare Dashboard → Your Domain → DNS → Records → Add record**, create:
     - **Type:** `A`
     - **Name:** `*` *(covers `traefik`, `whoami`, `nginx`, `portainer`, and any subdomain automatically)*
     - **IPv4 address:** `<YOUR_VPS_PUBLIC_IP>` *(run `curl -4 ifconfig.me` on your server to check it)*
     - **Proxy status:** **DNS Only (Grey Cloud)** or **Proxied (Orange Cloud)** *(if Proxied, set **Cloudflare SSL/TLS → Overview** to **`Full (Strict)`**).*
2. **Update `.env` and `traefik.yml`:**
   - Set `MY_DOMAIN` and `CF_DNS_API_TOKEN` (`Zone:Read` + `DNS:Edit`) in `.env`.
   - Replace `your-email@example.com` in [`traefik.yml`](./traefik.yml) with your real email address (Let's Encrypt rejects `@example.com`).

> ⚠️ **Don't Forget — Update Domain Name & Email Before Starting:**
> 1. **Domain Name in `.env`:** Change `MY_DOMAIN=example.com` to your real domain (and set Cloudflare credentials if using DNS-01).
> 2. **Email in [`traefik.yml`](./traefik.yml):** Let's Encrypt rejects `@example.com` — update `email`:
> ```yaml
> certificatesResolvers:
>   lets-encr:
>     acme:
>       email: your-email@example.com   # <-- Replace with your REAL email!
> ```

**1. Prepare & Start the Production Stack**
```bash
cp -a .env.example .env
# Edit .env with MY_DOMAIN and CF_DNS_API_TOKEN, and set your real email in traefik.yml
chmod 600 acme.json
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f docker-compose.apps.yml up -d
```

**2. 🔍 Inspect in the Secured Traefik Dashboard**
Navigate to `https://traefik.yourdomain.com/dashboard/` (note port `8080` is intentionally closed in production!). Log in with BasicAuth (**Username:** `admin`, **Password:** `password`, or the password you generated in `users_credentials`).
Inside the Dashboard, verify:
- **HTTP → Routers:** `dashboard@docker` (pointing to `api@internal` with `dashboard-auth@docker`), `whoami@docker`, `nginx@docker`, and `portainer@docker` are all **Green** with TLS enabled.
- **Certificates:** Your wildcard certificate (`*.yourdomain.com`) is active.
- **Services:** `portainer@docker` resolves to container port `:9000`.

**3. Teardown**
```bash
docker compose -f docker-compose.apps.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Production static config
- 📄 [`users_credentials`](./users_credentials) — Dashboard admin passwords
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Master reverse proxy stack
- 🐳 [`docker-compose.apps.yml`](./docker-compose.apps.yml) — Deploying applications behind the proxy
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Securing the Traefik Dashboard & API](https://doc.traefik.io/traefik/operations/dashboard/)
- [BasicAuth Middleware](https://doc.traefik.io/traefik/middlewares/http/basicauth/)
- [IPAllowList Middleware](https://doc.traefik.io/traefik/middlewares/http/ipallowlist/)
- [ACME Automatic HTTPS](https://doc.traefik.io/traefik/https/acme/)

---

[⬅️ Chapter 07 — Let's Encrypt DNS](../07-letsencrypt-dns-challenge-cloudflare/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 09 — Advanced Config](../09-advanced-configuration/README.md)