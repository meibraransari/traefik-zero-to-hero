# 🌐 Chapter 07 — Let's Encrypt (DNS Challenge & Wildcards)

The **DNS-01 Challenge** proves domain ownership by creating a temporary TXT record in your DNS provider (like Cloudflare). 
It is required if you want **Wildcard SSL Certificates** (`*.example.com`) or if your Traefik server is on a private intranet/home lab without Port 80 exposed.


---

## 👶 Beginner's Explanation (ELI5)
> *Instead of putting a statue in the front window (which requires Port 80 to be open to the world), Traefik calls your **landlord (Cloudflare DNS)** and has them temporarily update the public registry to prove you own the building.*

## 💡 Why do we need this?
> This is required if your internet provider blocks Port 80, or if you want a "Wildcard" certificate that instantly secures literally every subdomain (`*.yourdomain.com`) automatically!

---

---

## 🖼️ DNS Challenge Architecture

![Let's Encrypt DNS Challenge](../../images/traefik_lets_encrypt_dns.jpg)
> **Diagram Explanation:** Shows how Traefik uses a DNS provider API (like Cloudflare) to create a temporary TXT record. Let's Encrypt verifies this record globally, meaning your server doesn't even need port 80 exposed to the internet to get a secure wildcard certificate.

---

## 🏗️ ACME DNS-01 Validation Flow

```
[ Traefik Proxy ] ── 1. Tells LE "I want SSL for *.example.com"
         │
         │ 2. LE replies: "Create DNS TXT record: _acme-challenge=XYZ"
         │
         ▼
[ Cloudflare API ] ── 3. Traefik automatically creates TXT record using API key
         │
         │
[ Let's Encrypt ] ─── 4. Verifies TXT record via global DNS lookup
         │
         ▼
[ SSL Issued and saved to acme.json! ]
```

---

## ⚙️ Configuration Setup

### Step 1 — Define DNS Resolver (`traefik.yml`)
```yaml
certificatesResolvers:
  lets-encr:
    acme:
      email: your-real-email@yourdomain.com
      storage: /acme.json
      dnsChallenge:
        provider: cloudflare
        resolvers:
          - "1.1.1.1:53"
          - "8.8.8.8:53"
```

### Step 2 — Provide API Credentials
Traefik reads Cloudflare credentials from environment variables. Use a scoped **Cloudflare API Token** (`CF_DNS_API_TOKEN` with `Zone:DNS:Edit` permission — recommended) or legacy `CF_API_EMAIL` + `CF_API_KEY`.

### Step 3 — Request Wildcard Certs for a Container
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.whoami.entrypoints=websecure"
  - "traefik.http.routers.whoami.rule=Host(`whoami.$MY_DOMAIN`)"
  - "traefik.http.routers.whoami.tls.certresolver=lets-encr"
  - "traefik.http.routers.whoami.tls.domains[0].main=$MY_DOMAIN"
  - "traefik.http.routers.whoami.tls.domains[0].sans=*.$MY_DOMAIN"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
1. **Cloudflare Domain & Scoped Token:** A registered domain managed by Cloudflare DNS and an API Token with **`Zone:Read`** + **`Zone:DNS:Edit`** permissions.
2. **Cloudflare DNS Wildcard `A` Record:** `dnsChallenge` only creates a temporary `_acme-challenge` TXT record—you must add a DNS record in Cloudflare (**Type:** `A`, **Name:** `*`, **IPv4:** your VPS public IP; if Proxied/Orange Cloud, set SSL/TLS to **`Full (Strict)`**).
3. **Real Email in `traefik.yml`:** Replace `your-email@example.com` in [`traefik.yml`](./traefik.yml) and run `chmod 600 acme.json`.

> ⚠️ **Don't Forget — Update Domain Name & Email Before Starting:**
> 1. **Domain Name in `.env`:** Change `MY_DOMAIN=example.com` to your real domain (and set Cloudflare credentials if using DNS-01).
> 2. **Email in [`traefik.yml`](./traefik.yml):** Let's Encrypt rejects `@example.com` — update `email`:
> ```yaml
> certificatesResolvers:
>   lets-encr:
>     acme:
>       email: your-email@example.com   # <-- Replace with your REAL email!
> ```

**1. Prepare the Environment & Permissions**
```bash
cp -a .env.example .env
# Edit .env with MY_DOMAIN and CF_DNS_API_TOKEN
chmod 600 acme.json
docker network create traefik_net || true
```
Edit [`traefik.yml`](./traefik.yml) and replace `your-email@example.com` with your real email address.

**2. Start the Stack**
```bash
docker compose -f traefik-docker-compose.yml up -d
docker compose -f whoami-docker-compose.yml up -d
```

**3. Test the Wildcard SSL & 🔍 Inspect in Traefik Dashboard**
Open `https://whoami.yourdomain.com` and inspect the SSL certificate details in your browser—it should show `*.yourdomain.com`!
Then open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers → `whoami@docker`**, verify `CertResolver: lets-encr` and the `domains` SAN list (`*.yourdomain.com`).
- Under **Certificates**, confirm the wildcard certificate (`*.yourdomain.com`) is loaded from `/acme.json`.

> ☁️ **Cloudflare "Orange Cloud" Proxy Tip:**
> If you enable Cloudflare's orange-cloud proxy, set Cloudflare's **SSL/TLS encryption mode** to **Full (Strict)** (never *Flexible*, which causes an infinite `301` redirect loop with Traefik's HTTP→HTTPS redirect). Also configure `forwardedHeaders.trustedIPs` on `websecure` (see [Chapter 08](../08-production-ready-stack/README.md)) so Traefik logs and middlewares see real visitor IPs instead of Cloudflare's proxy IPs.

**4. Teardown**
```bash
docker compose -f whoami-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with Cloudflare DNS resolver
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik injecting CF credentials
- 🐳 [`whoami-docker-compose.yml`](./whoami-docker-compose.yml) — Requests wildcard cert
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [ACME DNS-01 Challenge & Providers](https://doc.traefik.io/traefik/https/acme/)
- [Routers & Wildcard TLS Domains](https://doc.traefik.io/traefik/routing/routers/)

---

[⬅️ Chapter 06 — Redirect HTTP to HTTPS](../06-http-to-https-redirect/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 08 — Production Stack](../08-production-ready-stack/README.md)