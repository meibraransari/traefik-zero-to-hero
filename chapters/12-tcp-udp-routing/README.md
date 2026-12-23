# 🔌 Chapter 12 — TCP & UDP Routing (Non-HTTP Backends)

Traefik is not limited to standard HTTP/HTTPS traffic. It functions as a high-performance **TCP and UDP Layer-4 reverse proxy** capable of routing databases (PostgreSQL, MySQL, Redis), game servers (Minecraft), SSH bastions, and DNS servers.


---

## 👶 Beginner's Explanation (ELI5)
> *Traefik isn't just for websites (HTTP)! It can also act as a traffic cop for **specialized trucks (TCP/UDP)** carrying database files, game server data, or SSH connections.*

## 💡 Why do we need this?
> If you want to host a Minecraft server or a PostgreSQL database and route it securely through a single open port without exposing the backend directly.

---

## 🖼️ Architecture Diagram

![TCP and UDP Routing Flow](../../images/traefik_tcp_udp.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ TCP & UDP Architectural Flow

```
[ Inbound TCP/UDP Traffic ]
             │
             ├─── [ Port 5432 ] ───▶ [ HostSNI: postgres.example.com ] ───▶ [ PostgreSQL DB ]
             │                             (TLS Terminated)
             │
             ├─── [ Port 6379 ] ───▶ [ HostSNI: * ] ──────────────────────▶ [ Redis Cache ]
             │                             (Raw Non-TLS TCP)
             │
             └─── [ Port 25565/UDP ] ────────────────────────────────────▶ [ Minecraft Server ]
                                           (Direct UDP Stream)
```

---

## 📋 Protocol Comparison Matrix

| Protocol | Router Type | Rule Syntax | TLS Handling Options |
|----------|-------------|-------------|----------------------|
| **HTTP / HTTPS** | `http.routers` | ``Host(`app.com`)`` | Terminated at Traefik or forwarded |
| **TCP with SNI** | `tcp.routers` | ``HostSNI(`db.example.com`)`` | Terminated at Traefik (TLS certificates) |
| **TCP Passthrough** | `tcp.routers` | ``HostSNI(`secure.example.com`)`` | `passthrough: true` (Encrypted to backend) |
| **Raw TCP** | `tcp.routers` | ``HostSNI(`*`)`` | Plain unencrypted stream forwarding |
| **UDP Streams** | `udp.routers` | (None — direct port mapping) | Raw UDP datagram routing |

---

## ⚙️ Configuration Examples

### 1. TCP Routing with TLS Termination & SNI Multiplexing
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.tcp.routers.postgres.entrypoints=postgres"
  - "traefik.tcp.routers.postgres.rule=HostSNI(`postgres.$MY_DOMAIN`)"
  - "traefik.tcp.routers.postgres.tls=true"
  - "traefik.tcp.routers.postgres.tls.certresolver=lets-encr"
  - "traefik.tcp.services.postgres.loadbalancer.server.port=5432"
```

### 2. TCP Routing with TLS Passthrough (End-to-End Encryption)
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.tcp.routers.secure-app.entrypoints=websecure"
  - "traefik.tcp.routers.secure-app.rule=HostSNI(`secure.$MY_DOMAIN`)"
  - "traefik.tcp.routers.secure-app.tls.passthrough=true"
  - "traefik.tcp.services.secure-app.loadbalancer.server.port=8443"
```

### 3. Raw TCP Stream (Non-TLS)
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.tcp.routers.redis.entrypoints=redis"
  - "traefik.tcp.routers.redis.rule=HostSNI(`*`)"
  - "traefik.tcp.services.redis.loadbalancer.server.port=6379"
```

### 4. Raw UDP Stream (e.g. Game Server / DNS)
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.udp.routers.minecraft.entrypoints=minecraft_udp"
  - "traefik.udp.services.minecraft.loadbalancer.server.port=25565"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Local TCP/UDP testing:** **Docker & Docker Compose v2**, `chmod 600 acme.json`, and free host ports **`80`**, **`443`**, **`5432`** (Postgres), **`6379`** (Redis), **`8080`** (Dashboard), and **`25565/udp`**.
- **CLI test clients (optional):** `redis-cli` (`redis-tools`) and `psql` (`postgresql-client`) on host (or run via temporary containers).
- **For real Postgres TLS certs (`lets-encr`):** Configure Cloudflare credentials in `.env`, wildcard `A` (`*`) DNS record, and real email in [`traefik.yml`](./traefik.yml).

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
docker compose -f postgres-docker-compose.yml up -d
docker compose -f redis-docker-compose.yml up -d
```

**2. Test the TCP Routing**
Test Redis (raw non-TLS TCP on port 6379):
```bash
redis-cli -h 127.0.0.1 -p 6379 ping
```
Or connect to PostgreSQL (TLS terminated via SNI on port 5432, using credentials from `postgres-docker-compose.yml`):
```bash
psql "host=postgres.example.com hostaddr=127.0.0.1 port=5432 user=myuser dbname=mydb sslmode=require"
```

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Switch from the **HTTP** tab to the **TCP** tab!
- Under **TCP → Routers**, verify `postgres@docker` (`HostSNI(\`postgres.example.com\`)` with TLS) and `redis@docker` (`HostSNI(\`*\`)`) are **Green**.
- Under **TCP → Services**, inspect the backend ports (`5432` and `6379`), and under **Overview → EntryPoints**, confirm `:5432`, `:6379`, and `:25565/udp` are listening.

**4. Teardown**
```bash
docker compose -f redis-docker-compose.yml down
docker compose -f postgres-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static configuration with custom TCP/UDP entrypoints
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Compose stack with exposed ports
- 🐘 [`postgres-docker-compose.yml`](./postgres-docker-compose.yml) — PostgreSQL with SNI TLS router
- ⚡ [`redis-docker-compose.yml`](./redis-docker-compose.yml) — Redis raw TCP router
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [TCP Routing & TLS Passthrough](https://doc.traefik.io/traefik/routing/tcp/)
- [UDP Stream Routing](https://doc.traefik.io/traefik/routing/udp/)

---

[⬅️ Chapter 11 — Quick Reference](../11-quick-reference-and-cheat-sheet/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 13 — Observability & Metrics](../13-observability-metrics-tracing/README.md)
