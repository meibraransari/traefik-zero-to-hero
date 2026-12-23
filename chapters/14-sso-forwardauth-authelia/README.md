# 🔐 Chapter 14 — Single Sign-On (SSO) with ForwardAuth & Authelia

Replace basic HTTP authentication with a centralized **2-Factor Authentication (2FA/MFA) SSO Portal** using **Authelia** and Traefik's `forwardauth` middleware.


---

## 👶 Beginner's Explanation (ELI5)
> *Instead of showing your ID to every single bouncer at every single room (BasicAuth), you check in at the front desk once, get an **all-access VIP wristband (Authelia)**, and walk through any door seamlessly!*

## 💡 Why do we need this?
> Logging into 15 different self-hosted apps individually is annoying. Single Sign-On (SSO) combined with 2-Factor Authentication makes your server feel like a professional enterprise ecosystem.

---

## 🖼️ Architecture Diagram

![SSO Authelia ForwardAuth Architecture](../../images/traefik_sso_authelia.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ ForwardAuth Authentication Flow

```
[ User Browser ]
       │  1. Request: https://whoami.example.com
       ▼
┌──────────────┐
│   Traefik    │
└──────┬───────┘
       │  2. ForwardAuth verification request
       ▼
┌──────────────┐
│   Authelia   │ ──── (If unauthenticated) ────▶ Redirect to https://auth.example.com (2FA Login)
└──────┬───────┘
       │  3. Authenticated (200 OK + User Headers)
       ▼
┌──────────────┐
│ Target App   │ ──── 4. Request delivered with:
│   (whoami)   │        • Remote-User: alice
└──────────────┘        • Remote-Email: alice@example.com
```

---

## ⚙️ Middleware Definition & Attachment

### Step 1 — Define ForwardAuth Middleware on Authelia Container
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.authelia.entrypoints=websecure"
  - "traefik.http.routers.authelia.rule=Host(`auth.$MY_DOMAIN`)"
  - "traefik.http.routers.authelia.tls.certresolver=lets-encr"
  # ForwardAuth Middleware Definition (Authelia v4.38+ endpoint)
  - "traefik.http.middlewares.authelia-auth.forwardauth.address=http://authelia:9091/api/authz/forward-auth"
  - "traefik.http.middlewares.authelia-auth.forwardauth.trustForwardHeader=true"
  - "traefik.http.middlewares.authelia-auth.forwardauth.authResponseHeaders=Remote-User,Remote-Groups,Remote-Name,Remote-Email"
```
> 💡 **Key Details:**
> - **v4.38+ Endpoint:** Authelia replaced `/api/verify?rd=...` with `/api/authz/forward-auth` (it reads `X-Forwarded-Proto`/`Host`/`Uri` automatically when `trustForwardHeader=true`).
> - **`authResponseHeaders`:** Copies the authenticated user's `Remote-User`, `Remote-Groups`, and `Remote-Email` headers into the request sent to your backend app!

### Step 2 — Protect Any Container with One Label
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.whoami.entrypoints=websecure"
  - "traefik.http.routers.whoami.rule=Host(`whoami.$MY_DOMAIN`)"
  - "traefik.http.routers.whoami.tls.certresolver=lets-encr"
  - "traefik.http.routers.whoami.middlewares=authelia-auth"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Public Domain & Ports:** A registered domain with DNS `A` records (`auth.yourdomain.com`, `whoami.yourdomain.com`, or wildcard `*`) pointing to your public server IP, and ports **`80`**, **`443`** open on your firewall (HTTP-01 ACME).
- **Config Setup:** Set `MY_DOMAIN` in `.env`, replace `your-email@example.com` in [`traefik.yml`](./traefik.yml), replace `example.com` in `authelia-configuration.yml` & `users_database.yml`, generate a real Argon2 password hash, and run `chmod 600 acme.json`.
- Host ports **`80`**, **`443`**, and **`8080`** free.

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
# Generate a real Argon2id password hash and paste it into users_database.yml:
docker run --rm authelia/authelia:latest authelia crypto hash generate argon2 --password 'YourStrongPassword'
# Also replace example.com in authelia-configuration.yml & users_database.yml with your real domain!
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f authelia-docker-compose.yml up -d
```

**2. Test the VIP SSO Experience**
Navigate to `https://whoami.yourdomain.com`. 
Traefik will intercept the request and redirect you to the Authelia login portal (`https://auth.yourdomain.com`).
Log in using Authelia credentials (**Username:** `alice`, **Password:** `YourStrongPassword` — whichever password you passed to `--password` above). Authelia will drop an SSO cookie in your browser and redirect you back to the secure app. You are now authenticated globally!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Middlewares**, click **`authelia-auth@docker`** (type `ForwardAuth`) and verify its `address` is `http://authelia:9091/api/authz/forward-auth` and `authResponseHeaders` includes `Remote-User`.
- Under **HTTP → Routers**, click **`whoami@docker`** to see the `authelia-auth` middleware guarding it, and check **`authelia@docker`** routing `auth.$MY_DOMAIN` to port `9091`.

**4. Teardown**
```bash
docker compose -f authelia-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with HTTP challenge & Docker provider
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik v3.8.2 proxy stack
- 🐳 [`authelia-docker-compose.yml`](./authelia-docker-compose.yml) — Authelia portal + Protected app stack
- 📄 [`authelia-configuration.yml`](./authelia-configuration.yml) — Authelia v4.38+ configuration with access control rules
- 📄 [`users_database.yml`](./users_database.yml) — Sample Authelia user database
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [ForwardAuth Middleware](https://doc.traefik.io/traefik/middlewares/http/forwardauth/)
- [Authelia Official Traefik Integration Guide](https://www.authelia.com/integration/proxies/traefik/)

---

[⬅️ Chapter 13 — Observability & Metrics](../13-observability-metrics-tracing/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 15 — Custom SSL & mTLS](../15-custom-ssl-and-mtls/README.md)
