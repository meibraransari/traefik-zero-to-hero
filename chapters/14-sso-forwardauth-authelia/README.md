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
- **Host Ports Free:** **`80`**, **`443`**, and **`8080`** free.
- **2FA App on Phone (for `two_factor` policy):** Install **Google Authenticator**, **Microsoft Authenticator**, or **Authy** (or temporarily switch `policy: two_factor` → `policy: one_factor` in [`authelia-configuration.yml`](./authelia-configuration.yml) for password-only SSO).

> ⚠️ **Don't Forget — Update Domain Name, Email & Authelia Config Before Starting:**
> 1. **`.env`:** Set `MY_DOMAIN=yourdomain.com`.
> 2. **[`traefik.yml`](./traefik.yml):** Replace `your-email@example.com` with your real email:
> ```yaml
> certificatesResolvers:
>   lets-encr:
>     acme:
>       email: your-email@example.com   # <-- Replace with your REAL email!
> ```
> 3. **[`authelia-configuration.yml`](./authelia-configuration.yml):** Replace **all 4 occurrences of `example.com`** with your real domain:
>    - `access_control.rules[0].domain`: `"whoami.yourdomain.com"`
>    - `session.cookies[0].domain`: `'yourdomain.com'`
>    - `session.cookies[0].authelia_url`: `'https://auth.yourdomain.com'`
>    - `session.cookies[0].default_redirection_url`: `'https://whoami.yourdomain.com'`
> 4. **[`users_database.yml`](./users_database.yml):** Paste a real Argon2id hash generated in Step 1 below (Authelia will reject the placeholder text!).

**1. Generate Password Hash & Start the Stack**
```bash
cp -a .env.example .env
# 1) Edit .env (set MY_DOMAIN=yourdomain.com)
# 2) Edit traefik.yml (replace your-email@example.com)
# 3) Edit authelia-configuration.yml (replace all 4 "example.com" values with your domain)
chmod 600 acme.json

# 4) Generate an Argon2id password hash and paste the "$argon2id$..." output into users_database.yml:
docker run --rm authelia/authelia:latest authelia crypto hash generate argon2 --password 'YourStrongPassword'

docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f authelia-docker-compose.yml up -d
```
*(Wait ~10 seconds and check `docker logs authelia` to verify Authelia started without YAML/hash errors!)*

**2. Log In & Set Up Google Authenticator (2FA via `/config/notification.txt`)**
Because this lab uses Authelia's local file notifier instead of an SMTP mail server, verification emails are written to **`/config/notification.txt`** inside the `authelia` container:

1. Open **`https://whoami.yourdomain.com`** in your browser. Traefik's `authelia-auth` middleware intercepts the request and redirects you to **`https://auth.yourdomain.com`**.
2. Sign in as **Username:** `alice`, **Password:** `YourStrongPassword` *(whatever password you passed to `--password` in Step 1)*.
3. Because `authelia-configuration.yml` enforces `policy: two_factor`, Authelia prompts you to register a **Two-Factor Authentication (2FA)** method. Click **Not registered yet? / Register device → One-Time Password (TOTP)** (for Google Authenticator).
4. Authelia will display: *"An email has been sent to your address to confirm your identity."* Read that verification message directly from the container:
   ```bash
   docker exec authelia cat /config/notification.txt
   ```
   *(Tip: If you clicked resend multiple times, read the newest link at the bottom with `docker exec authelia tail -n 25 /config/notification.txt`.)*
5. Copy the one-time **confirmation link** (or code) printed inside `/config/notification.txt` and open/paste it in your browser.
6. Authelia will display a **QR code**. Open **Google Authenticator** (or Authy) on your phone, scan the QR code, and enter the 6-digit TOTP code to finish registration.
7. Once verified, Authelia sets your `.yourdomain.com` SSO session cookie and redirects you back to **`https://whoami.yourdomain.com`**—look at the response headers printed by `whoami` confirming SSO worked:
   - `Remote-User: alice`
   - `Remote-Email: alice@example.com`
   - `Remote-Groups: admins,dev`

> 🩺 **Common Authelia Gotchas (If Redirect Loops or 403 Happen):**
> - **Infinite login redirect loop:** Check `session.cookies[0].domain` in [`authelia-configuration.yml`](./authelia-configuration.yml)—it must match your parent domain (`yourdomain.com`), not `example.com`.
> - **`403 Forbidden` after logging in:** Check `access_control.rules[0].domain` in [`authelia-configuration.yml`](./authelia-configuration.yml)—it must match `whoami.yourdomain.com`.
> - **Want password-only SSO (skip Google Authenticator)?** Change `policy: two_factor` → `policy: one_factor` in [`authelia-configuration.yml`](./authelia-configuration.yml) and run `docker compose -f authelia-docker-compose.yml restart authelia`.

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
