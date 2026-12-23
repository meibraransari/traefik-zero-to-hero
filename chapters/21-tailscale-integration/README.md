# 🦖 Chapter 21 — Tailscale Zero-Trust Integration

Traefik v3 introduces native support for **Tailscale**. This allows Traefik to automatically fetch SSL certificates from your Tailnet and route traffic securely over your private VPN mesh—without exposing any ports to the public internet!


---

## 👶 Beginner's Explanation (ELI5)
> *Taking your entire building off the public map. The only way to find it is to use a **secret underground tunnel system (Tailscale VPN)** that only your personal devices have the keys to.*

## 💡 Why do we need this?
> The ultimate security. Your apps literally do not exist on the public internet, yet you can access them with beautiful HTTPS URLs from anywhere in the world.

---

---

## 🖼️ Architecture Diagram

![Traefik Tailscale Zero-Trust Architecture](../../images/traefik_tailscale.jpg)
> **Diagram Explanation:** Authorized devices on your WireGuard Tailnet access private services via `*.ts.net` domains while Traefik automatically fetches MagicDNS TLS certificates from `tailscaled.sock` with zero public ports exposed.

---

## 🏗️ Tailscale VPN Flow

```
[ Tailscale Client ]
  (Laptop/Mobile)
        │
   (WireGuard VPN)
        │
┌───────▼───────┐
│   Tailscale   │ ─── 1. Traefik fetches SSL from Tailscale daemon
└───────┬───────┘
        │
┌───────▼───────┐
│    Traefik    │ ─── 2. Serves `https://my-app.tailnet-name.ts.net`
└───────┬───────┘
        │
┌───────▼───────┐
│  Internal App │ ─── 3. Completely hidden from public internet
└───────────────┘
```

---

## ⚙️ Configuration Setup

### Step 1 — Enable Tailscale Certificate Resolver (`traefik.yml`)
```yaml
certificatesResolvers:
  myresolver:
    tailscale: {}
```

### Step 2 — Route to Tailscale DNS Name
Use your machine's MagicDNS name from Tailscale (e.g., `app.machine-name.ts.net`).

```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.internal.entrypoints=websecure"
  - "traefik.http.routers.internal.rule=Host(`internal-app.machine-name.ts.net`)"
  - "traefik.http.routers.internal.tls.certresolver=myresolver"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Tailscale Running on Host:** Linux host with Tailscale installed and running so `/var/run/tailscale/tailscaled.sock` exists.
- **Tailscale Admin Console:** Enable both **MagicDNS** and **HTTPS Certificates** for your Tailnet, and replace `machine-name.ts.net` in [`traefik-tailscale-docker-compose.yml`](./traefik-tailscale-docker-compose.yml).
- **Docker & Docker Compose v2** and free host ports **`80`**, **`443`**, **`8080`**.

**1. Prepare & Start the Stack**
*(Ensure Tailscale is running on your Linux host, `/var/run/tailscale/tailscaled.sock` exists, and MagicDNS + HTTPS Certificates are enabled in your Tailscale Admin Console. Replace `machine-name.ts.net` with your Tailnet MagicDNS name.)*
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-tailscale-docker-compose.yml up -d
```

**2. Test the Secret Tunnel**
Ensure your local machine is connected to your Tailnet. 
Navigate to `https://internal-app.machine-name.ts.net`.
You will connect to the application over your private encrypted mesh network with a perfectly valid Let's Encrypt certificate generated dynamically by Tailscale!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`** (locally):
- Under **HTTP → Routers**, click **`internal@docker`** and confirm `CertResolver` shows **`myresolver`** (Tailscale).
- Under **Certificates**, inspect the Tailscale-provisioned `*.ts.net` certificate!

**4. Teardown**
```bash
docker compose -f traefik-tailscale-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with Tailscale resolver
- 🐳 [`traefik-tailscale-docker-compose.yml`](./traefik-tailscale-docker-compose.yml) — Traefik container mapping the Tailscale socket
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Tailscale Certificate Resolver](https://doc.traefik.io/traefik/https/tailscale/)
- [HTTPS & Certificate Resolvers Overview](https://doc.traefik.io/traefik/https/acme/)

---

[⬅️ Chapter 20 — Resilience & Zero-Trust](../20-resilience-failover-spiffe-and-security/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 22 — Kubernetes IngressRoute](../22-kubernetes-ingressroute/README.md)
