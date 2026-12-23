# 🔀 Chapter 06 — Redirect HTTP to HTTPS

In production, you generally want to force all HTTP traffic (Port 80) to securely redirect to HTTPS (Port 443). Traefik makes this trivial by applying a global `redirectScheme` on the `web` entrypoint.


---

## 👶 Beginner's Explanation (ELI5)
> *Imagine a visitor accidentally walks up to the **insecure back door** (HTTP/Port 80). Traefik immediately hands them a map and says, "Please walk around to the heavily armored front door (HTTPS/Port 443)."*

## 💡 Why do we need this?
> You never want users accidentally sending unencrypted passwords because they forgot to type `https://` in their browser address bar.

---

## 🖼️ Architecture Diagram

![HTTP to HTTPS Redirect Architecture](../../images/traefik_http_https_redirect.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ HTTP to HTTPS Redirect Flow

```
[ Browser: http://app.example.com ]
            │
            ▼
┌────────────────────────┐
│ EntryPoint `web` (:80) │
└───────────┬────────────┘
            │
            ▼
┌────────────────────────┐
│      HTTP Router       │ ── (matches all Host rules on :80)
└───────────┬────────────┘
            │
            ▼
┌────────────────────────┐
│     redirectScheme     │ ──▶ 301 Moved Permanently
│       Middleware       │     Location: https://app.example.com
└────────────────────────┘
            │
            ▼
[ Browser Automatically Upgrades to HTTPS ]
```

---

## ⚙️ Configuration Setup

### Global Redirect via Static Config (`traefik.yml`)
The most reliable method is to globally redirect the entire `web` entrypoint to `websecure`:

```yaml
entryPoints:
  web:
    address: ":80"
    http:
      redirections:
        entryPoint:
          to: websecure
          scheme: https
          permanent: true   # 301 (cached by browsers); use false (302) while testing
  websecure:
    address: ":443"
```

> 💡 **Why EntryPoint Redirection Beats Per-Container Labels:**
> - You configure it **once** in `traefik.yml` instead of repeating redirect labels on every app.
> - **ACME HTTP-01 Safe:** Traefik automatically gives `/.well-known/acme-challenge/` higher priority than this redirect, so Let's Encrypt HTTP-01 renewals continue working seamlessly!

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Local redirect test (`curl -I http://127.0.0.1` → `301`):** Works 100% locally with **Docker & Docker Compose v2** and ports **`80`**, **`443`**, **`8080`** free.
- **If issuing real HTTPS certs via `lets-encr`:** Set `MY_DOMAIN` + `CF_DNS_API_TOKEN` in `.env`, add a Cloudflare wildcard `A` (`*`) record to your VPS IP, replace `your-email@example.com` in [`traefik.yml`](./traefik.yml), and run `chmod 600 acme.json`.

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
```

**2. Test the Redirect**
Run a verbose curl request to port 80:
```bash
curl -I http://127.0.0.1
```
**Output Expectation:** You should receive an `HTTP/1.1 301 Moved Permanently` response, with a `Location: https://127.0.0.1/` header, proving Traefik is actively forcing traffic to HTTPS globally.

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **Overview → EntryPoints**, inspect `web (:80)` and `websecure (:443)`.
- Under **HTTP → Routers**, look for the auto-generated internal **`web-to-websecure@internal`** router and **`redirect-web-to-websecure@internal`** middleware (type `RedirectScheme`) created by `entryPoints.web.http.redirections`!

**4. Teardown**
```bash
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with global entrypoint redirection
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml)
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [EntryPoints Global HTTP-to-HTTPS Redirections](https://doc.traefik.io/traefik/routing/entrypoints/)
- [RedirectScheme Middleware](https://doc.traefik.io/traefik/middlewares/http/redirectscheme/)

---

[⬅️ Chapter 05 — Let's Encrypt HTTP](../05-letsencrypt-http-challenge/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 07 — Let's Encrypt DNS](../07-letsencrypt-dns-challenge-cloudflare/README.md)