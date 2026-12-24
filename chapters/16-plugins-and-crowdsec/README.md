# 🛑 Chapter 16 — Plugins & Advanced Security with CrowdSec

Traefik features an extensible plugin ecosystem allowing you to load middleware plugins to provide **CrowdSec Intrusion Prevention**, **GeoIP Blocking**, and **Custom Header Manipulation**.

> 📚 **New to Traefik Plugins?** Start with **[Chapter 26 — Traefik Plugins Deep Dive](../26-traefik-plugins-deep-dive/README.md)** for a complete beginner explanation of plugin types (`Middleware` vs `Provider`, `Yaegi v1/v2` vs `Wasm`), Catalog vs. Offline `localPlugins` installation, `/plugins-storage` caching, and troubleshooting!


---

## 👶 Beginner's Explanation (ELI5)
> *Hiring a **global security intelligence agency (CrowdSec)**. If someone tries to pick a lock in Paris, CrowdSec instantly shares their picture globally, and your Traefik receptionist in New York will automatically block them from entering your building.*

## 💡 Why do we need this?
> Active threat blocking. It stops thousands of bots, brute-forcers, and malicious hackers from even touching your applications.

---

## 🖼️ Architecture Diagram

![CrowdSec Security Architecture](../../images/traefik_crowdsec.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ CrowdSec Intrusion Prevention Flow

```
[ Inbound Request ]
        │
        ▼
 ┌─────────────┐
 │   Traefik   │ ──── 1. Intercept with CrowdSec Bouncer Plugin
 └──────┬──────┘
        │
        ├── 2. Query Local Decision API (LAPI) ──▶ ┌──────────────┐
        │                                          │   CrowdSec   │ (Global Threat Intel)
        │ ◀── 3. Decision: Allow or Ban (403) ──── └──────────────┘
        │
    (If Allowed)
        │
        ▼
 ┌─────────────┐
 │ Backend App │
 └─────────────┘
```

---

## ⚙️ Configuration Setup

### Step 1 — Declare Plugin in Static Config (`traefik.yml`)
```yaml
experimental:
  plugins:
    crowdsec:
      moduleName: "github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin"
      version: "v1.8.4"
```

### Step 2 — Configure Dynamic Middleware (`dynamic-crowdsec.yml`)
```yaml
http:
  middlewares:
    crowdsec-bouncer:
      plugin:
        crowdsec:
          enabled: true
          crowdsecMode: live
          crowdsecLapiKey: "YOUR_CROWDSEC_LAPI_KEY"
          crowdsecLapiHost: "crowdsec:8080"
          crowdsecLapiScheme: "http"
```

### Step 3 — Protect Routers
```yaml
labels:
  - "traefik.http.routers.my-app.middlewares=crowdsec-bouncer@file"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Internet Access at Startup:** Required on first boot so Traefik can download `crowdsec-bouncer-traefik-plugin` (`v1.8.4`) from the Plugin Catalog / GitHub.
- **Docker & Docker Compose v2**, **`curl`**, and host ports **`80`**, **`443`**, **`8080`** free.
- Remember to generate your CrowdSec LAPI key (`docker exec crowdsec cscli bouncers add traefik-bouncer`), put it into **`CROWDSEC_LAPI_KEY`** in `.env`, and run `../../scripts/set-env.sh` (`..\..\scripts\set-env.ps1` on Windows) before starting Traefik.

**1. Prepare & Start CrowdSec + Generate LAPI Key + Sync & Start Traefik**
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f crowdsec-docker-compose.yml up -d

# Wait ~10 seconds for CrowdSec LAPI to initialize, then generate a bouncer key:
sleep 10
docker exec crowdsec cscli bouncers add traefik-bouncer
```
Put the printed **API key** into `CROWDSEC_LAPI_KEY=` inside `.env`, then run [`set-env.sh`](../../scripts/set-env.sh) to automatically sync `crowdsecLapiKey` inside [`dynamic-crowdsec.yml`](./dynamic-crowdsec.yml) and start Traefik:
```bash
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
docker compose -f traefik-docker-compose.yml up -d
# (If Traefik was already running: docker compose -f traefik-docker-compose.yml restart traefik)
```

**2. Test the Security Bouncer**
1. Verify allowed traffic passes through (`200 OK`):
```bash
source .env
curl -i -H "Host: secure.${MY_DOMAIN}" http://127.0.0.1
```
2. Find the `traefik_net` Docker gateway IP your local `curl` traffic comes from, ban it in CrowdSec, and verify Traefik immediately blocks it with **`403 Forbidden`**:
```bash
GATEWAY_IP=$(docker network inspect traefik_net --format '{{(index .IPAM.Config 0).Gateway}}')
docker exec crowdsec cscli decisions add --ip "$GATEWAY_IP" --duration 5m
curl -i -H "Host: secure.${MY_DOMAIN}" http://127.0.0.1   # -> Expect 403 Forbidden!
```

```bash
# Unban when finished testing:
docker exec crowdsec cscli decisions delete --ip "$GATEWAY_IP"
```

**3. 🔍 Inspect in Traefik Dashboard**
```bash
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **Overview → Features / Plugins**, verify the `crowdsec` plugin loaded cleanly (no startup error).
- Under **HTTP → Middlewares**, inspect **`crowdsec-bouncer@file`** (type `Plugin`) and click **`whoami-target@docker`** under **HTTP → Routers** to verify the plugin middleware is attached.
```

**4. Teardown**
```bash
docker compose -f traefik-docker-compose.yml down
docker compose -f crowdsec-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with plugin declaration
- 📄 [`dynamic-crowdsec.yml`](./dynamic-crowdsec.yml) — Dynamic middleware configuration
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik proxy stack loading the plugin
- 🐳 [`crowdsec-docker-compose.yml`](./crowdsec-docker-compose.yml) — CrowdSec engine + protected `whoami` container
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Plugins Overview](https://doc.traefik.io/traefik/plugins/)
- [Traefik Official Plugin Catalog](https://plugins.traefik.io/)
- [CrowdSec Bouncer Plugin Repository](https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin)

---

[⬅️ Chapter 15 — Custom SSL & mTLS](../15-custom-ssl-and-mtls/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 17 — HTTP/3 & Brotli](../17-http3-quic-and-brotli/README.md)
