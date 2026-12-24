# 🖥️ Chapter 03 — Routing to Local IP Addresses (File Provider)

Sometimes you have applications that aren't running in Docker (e.g., a physical NAS, a Raspberry Pi, a virtual machine on your LAN, or a TrueNAS server). Traefik can route traffic to these using the **File Provider** (`dynamic_conf`).


---

## 👶 Beginner's Explanation (ELI5)
> *Not everyone works in the main office building! Sometimes the receptionist needs to route a visitor to an **off-site warehouse** across town. The File Provider allows Traefik to route traffic to things running entirely outside of Docker.*

## 💡 Why do we need this?
> If you have a Raspberry Pi running Pi-Hole on your network, or a physical TrueNAS server, you can still give them beautiful URLs like `nas.yourdomain.com` without them needing to be Docker containers.

---

## 🖼️ Architecture Diagram

![Local IP Routing Diagram](../../images/traefik_local_ip_routing.jpg)
> **Diagram Explanation:** Traefik watches the `dynamic_conf/` directory via its File Provider (`watch: true`). Whenever you add or edit a `.yml` file, Traefik hot-reloads the route with zero downtime and proxies incoming domain requests over your LAN to non-Docker targets like a router GUI, TrueNAS server, Raspberry Pi, or VM.

---

## 🏗️ External IP Routing Flow

```
[ Browser: router.example.com ]
            │
┌───────────▼───────────┐
│     Traefik (:80)     │ ◀── (Hot-reloads dynamic_conf/*.yml)
└───────────┬───────────┘
            │
            │ (Proxies to external LAN IP)
            ▼
┌────────────────────────┐
│ External Server / NAS  │
│   (192.168.1.50:80)    │
└────────────────────────┘
```

---

## ⚙️ Configuration Setup

### 1. Enable the File Provider (`traefik.yml`)
In [`traefik.yml`](./traefik.yml), Traefik watches `/dynamic_conf` and reloads changes automatically without restarting:
```yaml
providers:
  file:
    directory: "/dynamic_conf"
    watch: true
```

### 2. Define the External Route (`dynamic_conf/my-external-app.yml`)
In [`dynamic_conf/my-external-app.yml`](./dynamic_conf/my-external-app.yml):
```yaml
http:
  routers:
    router-external:
      rule: "Host(`router.example.com`)"
      service: "service-external"
      entryPoints:
        - web

  services:
    service-external:
      loadBalancer:
        servers:
          - url: "http://192.168.1.50:80" # Replace with your real LAN IP
```

### 3. Docker Provider vs. File Provider (When to Use Which?)

| Feature | Docker Provider (`@docker`) | File Provider (`@file`) |
|---|---|---|
| **Where rules live** | Container `labels:` | `dynamic_conf/*.yml` files |
| **Best for** | Docker containers | LAN servers, VMs, NAS, shared TLS/middlewares |
| **Live reload** | Automatic on container start/stop | Automatic on file save (`watch: true`) |
| **Cross-referencing** | Can attach `@file` middlewares! | Can define global `tls` & reusable middlewares |

### 4. Common Real-World LAN Scenarios
- **Load balance across multiple LAN servers:** Add multiple `- url:` lines under `servers:` (`http://192.168.1.50:80`, `http://192.168.1.51:80`).
- **Route to an app running directly on the Docker host:** Use `url: "http://host.docker.internal:8080"` and add `extra_hosts: ["host.docker.internal:host-gateway"]` to the `traefik` service in Compose (required on Linux).
- **Route to an HTTPS LAN device with a self-signed cert (Proxmox / TrueNAS / Router):** Define a `serversTransport` with `insecureSkipVerify: true` in your dynamic file and attach `serversTransport: insecure-lan@file` to your `loadBalancer`.
- **Test Hot-Reload (`watch: true`):** While Traefik is running, edit `router.example.com` inside `dynamic_conf/my-external-app.yml`, save the file, and refresh the Traefik Dashboard (`http://127.0.0.1:8080/dashboard/`)—the rule updates instantly without restarting Traefik!

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, with any previous `traefik` container stopped.
- Host ports **`80`** and **`8080`** free (plus a local/LAN target IP or the built-in test backend container).

**1. Configure `.env`, Sync YAML & Start the Stack**
> 💡 **No manual YAML editing needed:** [`dynamic_conf/my-external-app.yml`](./dynamic_conf/my-external-app.yml) does not expand `.env` natively. Set **`EXTERNAL_BACKEND_URL`** (and optionally `MY_DOMAIN`) in `.env`, and [`set-env.sh`](../../scripts/set-env.sh) updates `dynamic_conf/my-external-app.yml` for you automatically!

```bash
cp -a .env.example .env
# Edit .env and set EXTERNAL_BACKEND_URL=http://<YOUR_LAN_IP>:<PORT> (plus MY_DOMAIN if needed)

# Sync .env values into dynamic_conf/my-external-app.yml:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1

docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
```

**2. Test the Routing & 🔍 Inspect in Traefik Dashboard**
Run the following curl command matching `MY_DOMAIN` in `.env`:
```bash
source .env
curl -H "Host: router.${MY_DOMAIN}" http://127.0.0.1
```
*(If your configured `EXTERNAL_BACKEND_URL` is unreachable on your network, Traefik will return `502 Bad Gateway` / `504 Gateway Timeout`.)*

Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **Overview → Providers**, verify **File** is active alongside **Docker**.
- Under **HTTP → Routers**, look for **`router-external@file`** (notice the `@file` suffix instead of `@docker`!) and click it to verify it points to **`service-external@file`** (`http://192.168.1.50:80`).

**3. Teardown**
```bash
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Configured to watch the `/dynamic_conf` directory
- 📄 [`dynamic_conf/my-external-app.yml`](./dynamic_conf/my-external-app.yml) — Dynamic router & `loadBalancer` targeting a LAN IP
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik mounting `./dynamic_conf`
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [File Provider (Dynamic YAML/TOML)](https://doc.traefik.io/traefik/providers/file/)
- [HTTP Services & External Backends](https://doc.traefik.io/traefik/routing/services/)

---

[⬅️ Chapter 02 — Traefik Dashboard](../02-traefik-dashboard/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 04 — Middlewares & BasicAuth](../04-middlewares-basicauth/README.md)