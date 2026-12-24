# ⚡ Chapter 17 — HTTP/3 (QUIC) & Zstd/Brotli Compression

Traefik v3 brings native, production-ready support for **HTTP/3 over QUIC** and **Brotli compression**, providing massive latency reductions and better bandwidth utilization, especially for mobile clients.


---

## 👶 Beginner's Explanation (ELI5)
> *Upgrading the building's hallways with **high-speed moving walkways (HTTP/3)** and super-compressing all the mail so it takes up less space (Brotli).*

## 💡 Why do we need this?
> To make your websites load blazingly fast, reducing latency especially for users on spotty mobile data networks.

---

## 🖼️ Architecture Diagram

![HTTP/3 and Brotli Compression Flow](../../images/traefik_http3_brotli.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ HTTP/3 & QUIC Architectural Flow

```
[ Client / Browser ]
        │
        ├── 1. Initial Request (HTTP/1.1 or HTTP/2 over TCP) 
        │
┌───────▼───────┐
│    Traefik    │ ──── 2. Response with Header: `Alt-Svc: h3=":443"; ma=2592000`
└───────┬───────┘
        │
        ├── 3. Client switches to UDP ──────────────────────────┐
        │                                                       │
[ Client / Browser ] ◀── 4. Future Requests (HTTP/3 over UDP) ──┘
```

---

## ⚙️ Configuration Setup

### Step 1 — Enable HTTP/3 in Static Config (`traefik.yml`)
In Traefik v3.8, HTTP/3 is built-in (no `experimental.v3` flag needed). Enable `http3` on the `websecure` entrypoint and expose UDP port 443:

```yaml
entryPoints:
  websecure:
    address: ":443"
    http3:
      advertisedPort: 443
```

> 💡 **Why Both `443/tcp` and `443/udp` Are Required:**
> Browsers always make the first request over **TCP** (HTTP/1.1 or HTTP/2). Traefik responds with an `Alt-Svc: h3=":443"` header, and the browser immediately upgrades all subsequent requests to **QUIC over UDP port 443**. Make sure both `443/tcp` and `443/udp` are open in your firewall and Compose file!

### Step 2 — Enable Zstd, Brotli & Gzip Compression (Dynamic Config)
Traefik v3 natively supports `zstd`, `br` (Brotli), and `gzip` in priority order:

```yaml
http:
  middlewares:
    compress-brotli:
      compress:
        encodings:
          - zstd
          - br
          - gzip
        defaultEncoding: br
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Local compression test (`curl -skI --resolve ...`):** Requires **Docker & Docker Compose v2**, `chmod 600 acme.json`, and free host ports **`80/tcp`**, **`443/tcp`**, **`443/udp`** (for HTTP/3 QUIC!), and **`8080`**.
- **For real browser HTTP/3 (`h3`) over trusted HTTPS:** Requires a public domain `A` record pointing to your server, real email in [`traefik.yml`](./traefik.yml), and **both `443/tcp` and `443/udp` open** on your cloud firewall.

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
docker compose -f docker-compose.yml up -d
```

**2. Test HTTP/3 (QUIC) & Compression**
- **Test Compression locally with `curl` (use a `GET` request, not `-I` HEAD, so Traefik has a response body to compress!):**
```bash
source .env
curl -sk -D - -o /dev/null -H "Accept-Encoding: br, zstd, gzip" \
  --resolve "http3.${MY_DOMAIN}:443:127.0.0.1" \
  "https://http3.${MY_DOMAIN}:443"
```
**Output Expectation:** Look for **`content-encoding: br`** (or `zstd`) AND **`alt-svc: h3=":443"; ma=86400`** advertising HTTP/3 support!
- **Test HTTP/3 (`h3`) in Browser:** On a public domain with `443/tcp` and `443/udp` open, open Chrome/Firefox Developer Tools (`F12` → Network tab) and check the `Protocol` column—it will switch from `h2` to **`h3`**!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **Overview → EntryPoints**, verify `websecure (:443)` has **HTTP/3** enabled.
- Under **HTTP → Middlewares**, click **`compress-brotli@file`** to inspect the `zstd`, `br`, `gzip` compression list, and check **`app-brotli@docker`** under **HTTP → Routers**.

**4. Teardown**
```bash
docker compose -f docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config enabling HTTP/3 and QUIC
- 📄 [`dynamic-compress.yml`](./dynamic-compress.yml) — Dynamic middleware for Brotli compression
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik container exposing 443/UDP
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [EntryPoints & HTTP/3 (QUIC)](https://doc.traefik.io/traefik/routing/entrypoints/)
- [Compress Middleware (Zstd, Brotli, Gzip)](https://doc.traefik.io/traefik/middlewares/http/compress/)

---

[⬅️ Chapter 16 — Plugins & Security](../16-plugins-and-crowdsec/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 18 — Canary & Mirroring](../18-canary-and-mirroring/README.md)
