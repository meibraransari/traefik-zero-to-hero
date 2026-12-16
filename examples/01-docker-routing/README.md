# 🐳 Chapter 01 — Routing to Docker Containers

Traefik shines with Docker. It listens to the Docker daemon and automatically generates routing rules based on the **labels** attached to your containers. No manual `nginx.conf` reloading is required!


---

## 👶 Beginner's Explanation (ELI5)
> *Imagine giving every employee in that office building a **sticky note** with their name on it. As soon as they walk in, the receptionist reads the sticky note and automatically knows where to send their mail. Docker labels are exactly those sticky notes!*

## 💡 Why do we need this?
> It prevents you from ever having to manually edit a configuration file or restart your proxy when you launch a new container.

---

---

## 🖼️ Docker Routing Architecture

![Traefik Routing Flow](../../images/traefik_routing_flow.jpg)
> **Diagram Explanation:** A client sends an HTTP request to Traefik on Port 80 (`web`). Traefik continuously watches Docker events via `/var/run/docker.sock`, matches the `Host(\`whoami.example.com\`)` rule from the container's labels, and proxies the request over the shared `traefik_net` bridge network to the target container.

---

## 🏗️ Docker Dynamic Auto-Discovery

```
[ Browser: whoami.example.com ]
              │
 ┌────────────▼────────────┐
 │      Traefik (:80)      │ ◀── (Watches /var/run/docker.sock events) ──┐
 └────────────┬────────────┘                                             │
              │                                                          │
              │ (Matches Host(`whoami.example.com`) over traefik_net)   │
              ▼                                                          │
   ┌─────────────────────┐                                               │
   │  Docker Container   │ ── (Labels: traefik.enable=true, Host, Port) ─┘
   │  (whoami / nginx)   │
   └─────────────────────┘
```

---

## ⚙️ Key Concepts & Docker Label Syntax

### 1. Why `exposedByDefault: false`?
In [`traefik.yml`](./traefik.yml), we set `providers.docker.exposedByDefault: false`. This is an important security safeguard: Traefik ignores **all** containers (databases, Redis, internal workers) unless you explicitly opt them in with `traefik.enable=true`.

### 2. Essential Container Labels
Attach these labels to any application container you want Traefik to expose:

```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.my-app.entrypoints=web"
  - "traefik.http.routers.my-app.rule=Host(`app.$MY_DOMAIN`)"
  # Optional if the container exposes a single port (e.g., 80);
  # REQUIRED if it exposes multiple ports or a custom port (e.g., Portainer on 9000):
  - "traefik.http.services.my-app.loadbalancer.server.port=80"
```

### 3. Shared Network & Multi-Network Containers
Traefik and your app containers must share the same Docker bridge network (`traefik_net`). If a container is connected to **two or more** networks (for example, `traefik_net` and a private `db_net`), add this label so Traefik always picks the right IP:
```yaml
  - "traefik.docker.network=traefik_net"
```

### 4. Step-by-Step Discovery Workflow (Under the Hood)
1. You run `docker compose up -d` on an app container (`whoami`).
2. The Docker daemon emits a `container start` event on `/var/run/docker.sock`.
3. Traefik checks `traefik.enable=true`, reads the router (`entrypoints`, `rule`) and service (`server.port`) labels, and resolves the container's `traefik_net` IP.
4. Traefik updates its live routing table in milliseconds—**zero restarts and zero dropped connections**.

### 5. Compose Project Isolation (`name:`)
Each Compose file in this course sets a distinct top-level `name:` (e.g., `name: ch01-traefik`, `name: ch01-whoami`) so running multiple Compose files in the same folder never triggers Docker's `Found orphan containers` warning.

---

## 🚀 Demo Time: Step-by-Step Practical

**1. Prepare & Start the Stack**
Open your terminal in this chapter's folder and run:
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f whoami-docker-compose.yml up -d
```

**2. Test the Routing & 🔍 Inspect in Traefik Dashboard**
Run `curl` (simulating a browser `Host` header without needing DNS or `/etc/hosts`):
```bash
curl -H "Host: whoami.example.com" http://127.0.0.1
```
Then open **`http://127.0.0.1:8080/dashboard/`** and check **HTTP → Routers** (`whoami@docker`) and **HTTP → Services** (`whoami@docker`) to see the auto-discovered route and container IP! *(We'll explore every Dashboard screen in depth in Chapter 02.)*

*(Optional)* Try these two quick experiments:
1. Spin up the other included apps (`nginx-docker-compose.yml`, `apache-docker-compose.yml`, or `portainer-docker-compose.yml`—notice Portainer explicitly sets `loadbalancer.server.port=9000`!).
2. **Test automatic Round-Robin Load Balancing** by scaling `whoami` to 3 replicas (`container_name` must be commented out if scaling, or watch a service scale in the Dashboard): notice in `whoami`'s output that Traefik injects `X-Forwarded-For`, `X-Forwarded-Host`, and `X-Real-Ip` headers so your backend app always knows the original client request details!

**3. What Just Happened?**
- You sent an HTTP request on Port 80 to your local machine with `Host: whoami.example.com`.
- Traefik read the container's labels from the Docker socket and matched `Host(\`whoami.example.com\`)`.
- Traefik forwarded the request over `traefik_net` to the `whoami` container's port `80` and returned the container metadata.

**4. Teardown**
```bash
docker compose -f whoami-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Basic static config
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — The core Traefik reverse proxy
- 🐳 [`whoami-docker-compose.yml`](./whoami-docker-compose.yml) — A simple HTTP testing app
- 🐳 [`nginx-docker-compose.yml`](./nginx-docker-compose.yml) — An Nginx container mapped dynamically
- 🐳 [`apache-docker-compose.yml`](./apache-docker-compose.yml) — An Apache container mapped dynamically
- 🐳 [`portainer-docker-compose.yml`](./portainer-docker-compose.yml) — Portainer Docker GUI mapped
- 🔒 [`.env.example`](./.env.example)

---

[⬅️ Chapter 00 — What is Traefik & How to Use It](../00-what-is-traefik/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 02 — Traefik Dashboard](../02-traefik-dashboard/README.md)