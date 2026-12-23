# 🐳 Chapter 01 — Routing to Docker Containers

Traefik shines with Docker. It listens directly to the Docker daemon and automatically routes incoming requests to the right container based on **Docker labels**—no manual `nginx.conf` editing, no reloading, and **no need to expose container ports to the host**.

---

## 👶 Beginner's Explanation (ELI5)
> *Imagine giving every employee in an office building a **sticky note** (Docker labels) with their name and room number. When a visitor arrives at the front door (Port 80) asking for "Nginx" or "Portainer", the receptionist (Traefik) reads the sticky notes and sends each visitor straight to the right internal room—even though everyone shares the exact same front door!*

## 💡 Why do we need this?
> Without a reverse proxy router, running 4 web apps on one server forces you to expose 4 ugly ports (`:8081`, `:8082`, `:8083`, `:9000`). With Traefik routing, **all apps share Port 80 (and 443)** cleanly by domain name or URL path (`whoami.example.com`, `nginx.example.com`, `portainer.example.com`).

---

## 🖼️ Docker Routing Architecture

![Traefik Routing Flow](../../images/traefik_routing_flow.jpg)
> **Diagram Explanation:** Clients send HTTP requests to Traefik on Port 80 (`web`). Traefik continuously watches Docker events via `/var/run/docker.sock`, reads each container's labels, and routes traffic over the private `traefik_net` bridge network to the right internal container port (`:80` or `:9000`).

---

## 🏗️ Multi-Container Host-Based Routing on One Port

```
                          ┌── Host: whoami.example.com    ──▶ [ whoami (:80) ]
                          │
[ All Requests (:80) ] ───┼── Host: nginx.example.com     ──▶ [ nginx (:80) ]
         │                │
   ┌─────▼─────┐          ├── Host: apache.example.com    ──▶ [ apache (:80) ]
   │  Traefik  │──────────┤
   │ (Port 80) │          └── Host: portainer.example.com ──▶ [ portainer (:9000) ]
   └─────▲─────┘
         │  (Watches /var/run/docker.sock for container start/stop & labels)
   [ Docker Engine ]
```

**Notice:** None of the backend containers (`whoami`, `nginx`, `apache`, `portainer`) publish `ports:` on the host! Only Traefik opens port `80`. All backend traffic flows privately inside Docker's `traefik_net` network.

---

## ⚙️ How Docker Routing Works (Every Component Explained)

### 1. Traefik's Static Config (`traefik.yml`)
In [`traefik.yml`](./traefik.yml), three blocks power Docker routing:
```yaml
entryPoints:
  web:
    address: ":80"          # Front door listening on HTTP port 80

providers:
  docker:
    endpoint: "unix:///var/run/docker.sock" # Listens to Docker container events
    exposedByDefault: false # Safety: ignore containers unless traefik.enable=true
```
- **Why `/var/run/docker.sock:ro`?** Mounted read-only in [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) so Traefik can detect containers starting and stopping in real time.
- **Why `exposedByDefault: false`?** Without this, Traefik would try to expose internal databases (Postgres, Redis) on the web! Always keep it `false` and opt containers in explicitly with `traefik.enable=true`.

### 2. Essential Docker Routing Labels (On Each App Container)
```yaml
labels:
  # 1. Opt this container into Traefik
  - "traefik.enable=true"

  # 2. Which EntryPoint port(s) accept requests for this router
  - "traefik.http.routers.my-app.entrypoints=web"

  # 3. Routing Rule (MUST use backticks ``, never single quotes '')
  - "traefik.http.routers.my-app.rule=Host(`app.$MY_DOMAIN`)"

  # 4. Internal container port (optional if 80; REQUIRED for custom/multi ports like 9000)
  - "traefik.http.services.my-app.loadbalancer.server.port=80"

  # 5. Required ONLY if the container is attached to 2+ Docker networks
  # - "traefik.docker.network=traefik_net"
```

### 3. All Ways Traefik Can Route Requests (Router Rule Reference)
You are not limited to single domains—Traefik v3 routers can match on domains, paths, methods, headers, and queries:

| Routing Pattern | Docker Label `.rule` Example | When Traefik Matches |
|---|---|---|
| **Exact Domain** | ``Host(`whoami.example.com`)`` | Matches `Host: whoami.example.com` |
| **Multiple Domains (OR)** | ``Host(`a.example.com`) \|\| Host(`b.example.com`)`` | Matches either domain |
| **Regex Subdomains** | ``HostRegexp(`^[a-z]+\.example\.com$`)`` | Matches dynamic subdomains (Go regex) |
| **Domain + Path Prefix** | ``Host(`app.example.com`) && PathPrefix(`/api`)`` | Routes `/api/*` to a specific backend container |
| **Exact Path** | ``Host(`app.example.com`) && Path(`/health`)`` | Routes only `/health` |
| **HTTP Method** | ``Host(`api.example.com`) && Method(`POST`, `PUT`)`` | Routes write requests to a separate service |
| **Header or Query** | ``Host(`app.example.com`) && Header(`X-Beta`, `true`)`` | Canary/testing routing by header (or `Query(...)`) |
| **Negation (NOT)** | ``Host(`app.example.com`) && !PathPrefix(`/admin`)`` | Matches everything except `/admin` |

### 4. Rule Priority (When Two Rules Overlap)
If Container A has ``Host(`app.example.com`)`` and Container B has ``Host(`app.example.com`) && PathPrefix(`/api`)``, which one wins for `/api`?
- **By default, Traefik evaluates longer rules first**, so Container B automatically wins!
- You can override priority manually on any router with:
  ```yaml
  - "traefik.http.routers.my-app.priority=200"
  ```

### 5. Explicit Service Naming & Multiple Routers on One Container
- By default, a container's router auto-links to the container's implicit service. If you define multiple routers on one container (or attach a custom `loadbalancer.server.port`), link them explicitly:
  ```yaml
  - "traefik.http.routers.portainer.service=portainer"
  - "traefik.http.services.portainer.loadbalancer.server.port=9000"
  ```
- **Rule of Unique Names:** Every container's router name (`whoami`, `nginx`, `apache`, `portainer`) must be unique across all running stacks so rules don't overwrite each other.

### 6. Step-by-Step Discovery & Request Lifecycle
1. You start a container (`docker compose -f whoami-docker-compose.yml up -d`).
2. Docker emits a `start` event on `/var/run/docker.sock`.
3. Traefik checks `traefik.enable=true`, reads the router (`entrypoints`, `rule`) and service (`server.port`) labels, and looks up the container's IP on `traefik_net`.
4. A request arrives on `:80` with `Host: whoami.example.com` → EntryPoint `web` hands it to Router `whoami` → Traefik proxies it to `<container-ip>:80` and injects `X-Forwarded-For`, `X-Forwarded-Host`, and `X-Real-Ip` headers!
5. Notice each Compose file uses a unique top-level `name:` (`ch01-traefik`, `ch01-whoami`, etc.) so Docker Compose never prints `Found orphan containers` warnings.

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed):** Uses `curl -H "Host: ..."` against `127.0.0.1`.
- **Docker & Docker Compose v2** running, with any previous Traefik container stopped (`./scripts/reset-labs.sh`).
- Host ports **`80`** and **`8080`** free.

**1. Prepare & Start Traefik + Multiple Containers**
Open your terminal in this chapter's folder and run:
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d

# Start 4 completely different apps behind ONE Traefik proxy on Port 80:
docker compose -f whoami-docker-compose.yml up -d
docker compose -f nginx-docker-compose.yml up -d
docker compose -f apache-docker-compose.yml up -d
docker compose -f portainer-docker-compose.yml up -d
```

**2. Test Routing to Each Container (All on Port 80!)**
Use `curl` with the `Host:` header (simulating browser domains without needing DNS or `/etc/hosts`):
```bash
curl -H "Host: whoami.example.com" http://127.0.0.1
curl -I -H "Host: nginx.example.com" http://127.0.0.1
curl -I -H "Host: apache.example.com" http://127.0.0.1
curl -I -H "Host: portainer.example.com" http://127.0.0.1
```
**Output Expectation:**
- `whoami.example.com` returns container hostname, internal IP (`172.x.x.x`), and `X-Forwarded-Host: whoami.example.com`.
- `nginx.example.com` returns `Server: nginx/...`.
- `apache.example.com` returns `Server: Apache/...`.
- `portainer.example.com` returns Portainer's UI page—routed internally to port **`9000`** without exposing port `9000` on your host!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Go to **HTTP → Routers**: You will see all 4 auto-discovered routers (`whoami@docker`, `nginx@docker`, `apache@docker`, `portainer@docker`) in **Green**.
- Go to **HTTP → Services**: Click `portainer@docker` to confirm Traefik mapped it to `:9000`, while `whoami@docker`, `nginx@docker`, and `apache@docker` mapped to `:80`!
*(We will explore every Dashboard screen in depth in Chapter 02.)*

**4. Common Beginner Mistakes to Watch For**

| Symptom | Cause | Fix |
|---|---|---|
| `404 page not found` | Missing `traefik.enable=true`, typo in `Host(...)`, or wrong `entrypoints` | Check Router status in Dashboard & label spelling |
| `502 Bad Gateway` | App listens on a non-80 port (like `9000` or `3000`) without `server.port` label | Add `traefik.http.services.<name>.loadbalancer.server.port=<PORT>` |
| `504 Gateway Timeout` | App is not on `traefik_net` or is on multiple networks | Attach `traefik_net` and set `traefik.docker.network=traefik_net` |
| Router turns **Red** in Dashboard | Used single quotes `Host('...')` instead of backticks ``Host(`...`)`` | Always use backticks (<code>&#96;</code>) inside `.rule=` |

**5. Teardown**
```bash
docker compose -f portainer-docker-compose.yml down
docker compose -f apache-docker-compose.yml down
docker compose -f nginx-docker-compose.yml down
docker compose -f whoami-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Basic static config (`web :80`, Docker provider, Dashboard `:8080`)
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — The core Traefik reverse proxy
- 🐳 [`whoami-docker-compose.yml`](./whoami-docker-compose.yml) — Simple HTTP inspection app (`:80`)
- 🐳 [`nginx-docker-compose.yml`](./nginx-docker-compose.yml) — Nginx container mapped dynamically (`:80`)
- 🐳 [`apache-docker-compose.yml`](./apache-docker-compose.yml) — Apache container mapped dynamically (`:80`)
- 🐳 [`portainer-docker-compose.yml`](./portainer-docker-compose.yml) — Portainer GUI showing custom internal port (`:9000`)
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Docker Provider Reference](https://doc.traefik.io/traefik/providers/docker/)
- [HTTP Routers & Rule Matchers](https://doc.traefik.io/traefik/routing/routers/)
- [HTTP Services & Load Balancing](https://doc.traefik.io/traefik/routing/services/)

---

[⬅️ Chapter 00 — What is Traefik & How to Use It](../00-what-is-traefik/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 02 — Traefik Dashboard](../02-traefik-dashboard/README.md)
