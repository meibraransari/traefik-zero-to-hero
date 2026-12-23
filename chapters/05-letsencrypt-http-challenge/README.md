# 🔒 Chapter 05 — Let's Encrypt (HTTP Challenge)

Traefik can automatically request and renew free SSL certificates from **Let's Encrypt** using the **HTTP-01 Challenge**. This is the simplest way to get SSL for public-facing domains.


---

## 👶 Beginner's Explanation (ELI5)
> *Let's Encrypt is a trusted ID badge printer. Traefik asks for a badge (SSL cert), and Let's Encrypt says, "Prove you own this building by putting a **specific statue in the front window (Port 80)** where I can see it." Traefik does this automatically.*

## 💡 Why do we need this?
> To get the green padlock (HTTPS) in your browser so passwords and private data aren't stolen by hackers on public Wi-Fi.

---

---

## 🖼️ HTTP Challenge Architecture

![Let's Encrypt HTTP Challenge](../../images/traefik_lets_encrypt_http.jpg)
> **Diagram Explanation:** This diagram visualizes the HTTP-01 challenge process. Traefik requests a certificate, and Let's Encrypt sends a verification token. Traefik automatically creates a temporary route on port 80 to host this token so Let's Encrypt can verify domain ownership over the public internet.

---

## 🏗️ ACME HTTP-01 Validation Flow

```
[ Let's Encrypt Server ]
         │
         │ 1. Traefik says: "I own app.example.com"
         │ 2. LE says: "Prove it. Put token X at http://app.example.com/.well-known/acme-challenge/Y"
         ▼
 ┌───────────────┐
 │    Traefik    │ ─── 3. Intercepts HTTP request from LE
 └───────┬───────┘
         │
         │ 4. Traefik serves the token on Port 80 automatically
         ▼
[ SSL Issued and saved to acme.json! ]
```

⚠️ **Requirement:** Port 80 *must* be open and accessible from the public internet for Let's Encrypt to verify the token.

---

## ⚙️ Configuration Setup

### Step 1 — Define Certificate Resolver (`traefik.yml`)
```yaml
certificatesResolvers:
  lets-encr:
    acme:
      email: your-real-email@yourdomain.com
      storage: /acme.json
      httpChallenge:
        entryPoint: web
```

### Step 2 — Request Certs for a Container
Switch the entrypoint to `websecure` (port 443) and specify the resolver:

```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.whoami.entrypoints=websecure"
  - "traefik.http.routers.whoami.rule=Host(`whoami.$MY_DOMAIN`)"
  - "traefik.http.routers.whoami.tls.certresolver=lets-encr"
```

> 💡 **Rate Limits & Auto-Renewal:**
> - **Staging First:** Let's Encrypt production allows only ~5 failed validations/hour per hostname. Uncomment `caServer: https://acme-staging-v02.api.letsencrypt.org/directory` in `traefik.yml` while testing!
> - **Automatic Renewal:** Traefik stores issued certs inside `/acme.json` and automatically renews them ~30 days before expiry with zero downtime.

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
1. A real domain name whose DNS `A` record points to your server's **public IP** (e.g., `whoami.yourdomain.com -> YOUR_PUBLIC_IP`).
2. **Port 80 & Port 443** open and reachable from the public internet (Let's Encrypt cannot validate `localhost` or private LAN IPs via HTTP-01!).
3. Replace `your-email@example.com` in [`traefik.yml`](./traefik.yml) with your real email address (Let's Encrypt rejects `@example.com`) and run `chmod 600 acme.json`.

> ⚠️ **Don't Forget — Update Domain Name & Email Before Starting:**
> 1. **Domain Name in `.env`:** Change `MY_DOMAIN=example.com` to your real domain (and set Cloudflare credentials if using DNS-01).
> 2. **Email in [`traefik.yml`](./traefik.yml):** Let's Encrypt rejects `@example.com` — update `email`:
> ```yaml
> certificatesResolvers:
>   lets-encr:
>     acme:
>       email: your-email@example.com   # <-- Replace with your REAL email!
> ```

**1. Prepare the Configuration & Permissions**
```bash
cp -a .env.example .env
# Edit .env and set MY_DOMAIN=yourdomain.com

# CRITICAL: Traefik rejects acme.json if permissions are too open!
chmod 600 acme.json

# Create the shared Docker network if it does not exist yet
docker network create traefik_net || true
```
- Edit [`traefik.yml`](./traefik.yml) and replace `your-email@example.com` with a **real email address** (Let's Encrypt rejects `@example.com`).
- *(Tip)* While testing, uncomment `caServer: https://acme-staging-v02.api.letsencrypt.org/directory` in `traefik.yml` to avoid hitting Let's Encrypt's strict production rate limits.

**2. Start the Stack**
```bash
docker compose -f traefik-docker-compose.yml up -d
docker compose -f whoami-docker-compose.yml up -d
```

**3. Verify Certificate Issuance**
Check the Traefik logs to watch the ACME HTTP-01 challenge succeed:
```bash
docker logs -f traefik
```
Then open your browser and navigate to `https://whoami.yourdomain.com`. You should see the green padlock indicating a valid Let's Encrypt SSL certificate!

**4. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers**, verify **`whoami@docker`** shows the green **TLS shield icon** with `CertResolver: lets-encr` and EntryPoint `websecure`.
- Open the **Certificates** view to confirm your issued ACME certificate (`whoami.yourdomain.com`), issuer, and expiry date!

> **Troubleshooting Common HTTP-01 Failures:**
> - `permissions 644 for /acme.json are too open`: Run `chmod 600 acme.json` and restart Traefik.
> - `invalid contact / example.com`: Replace `your-email@example.com` in `traefik.yml` with a real email.
> - `Timeout during connect (likely firewall problem)`: Ensure TCP port 80 is forwarded to your server and not blocked by your ISP/firewall.
> - `env file .env not found` or empty `$MY_DOMAIN`: Ensure you ran `cp -a .env.example .env` and set `MY_DOMAIN`.

**5. Teardown**
```bash
docker compose -f whoami-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with HTTP challenge resolver
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Mounts `acme.json` for certificate storage
- 🐳 [`whoami-docker-compose.yml`](./whoami-docker-compose.yml) — Example app with `certresolver` label
- 🐳 [`nginx-docker-compose.yml`](./nginx-docker-compose.yml)
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Let's Encrypt / ACME Certificate Resolvers](https://doc.traefik.io/traefik/https/acme/)
- [EntryPoints & TLS Configuration](https://doc.traefik.io/traefik/routing/entrypoints/)

---

[⬅️ Chapter 04 — Middlewares](../04-middlewares-basicauth/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 06 — Redirect HTTP to HTTPS](../06-http-to-https-redirect/README.md)