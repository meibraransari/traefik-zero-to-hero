# 🛡️ Chapter 20 — Resilience (Failover, Circuit Breaker, Status Retries) & Zero-Trust (SPIFFE & Socket Proxy)

Production environments need both **high availability** when backends misbehave and **least-privilege security** around the Docker socket and service-to-service TLS. This chapter covers:

1. **Docker Socket Proxy (`docker-socket-proxy`):** Eliminates root-equivalent `/var/run/docker.sock` exposure by filtering Docker API endpoints through a read-only proxy.
2. **Resilience Triad (`failover`, `circuitBreaker`, `retry` with `status`):** Automatically retries 5xx responses, trips unhealthy upstreams, and switches traffic to a healthy fallback service.
3. **SPIFFE / SPIRE Workload Identity:** Zero-trust mTLS between Traefik and backend workloads using short-lived X.509 SVIDs.

---

## 👶 Beginner's Explanation (ELI5)
> - **Docker Socket Proxy:** *Instead of giving the receptionist the master key to the entire building, you give them a read-only intercom that can only ask "who is working today?"*
> - **Failover & Circuit Breaker:** *If Kitchen A catches fire (500 errors), the circuit breaker stops sending orders there and the failover switch automatically routes orders to Kitchen B.*
> - **SPIFFE:** *Automatic, self-rotating cryptographic ID badges between Traefik and every backend room.*

## 💡 Why do we need this?
> Mounting `/var/run/docker.sock` directly into an internet-facing container is a well-known privilege escalation risk. Combined with `failover`, status-code `retry`, and `circuitBreaker`, your Traefik edge becomes both harder to compromise and resilient to backend outages.

---

## 🖼️ Architecture Diagram

![Traefik v3.8 Resilience & Docker Socket Proxy](../../images/traefik_resilience_socket_proxy.jpg)
> **Diagram Explanation:** Traefik connects read-only through `docker-socket-proxy` (`tcp://socket-proxy:2375`) and protects upstreams using `retry` (`502/503/504`), `circuitBreaker`, and an active `healthCheck` `failover` between `primary-svc` and `backup-svc`.

---

## 🏗️ Hardened Resilience Architecture

```
[ Docker Daemon ] ◀── (Read-Only Allowlist) ── [ docker-socket-proxy:2375 ]
                                                           ▲
                                                           │
[ Client ] ──▶ [ Traefik v3.8.2 ] ──▶ [ Retry (502/503/504) + CircuitBreaker ]
                                                           │
                                              ┌────────────┴────────────┐
                                              ▼                         ▼
                                       [ Primary App ]           [ Fallback App ]
                                        (HealthCheck)             (Auto Backup)
```

---

## ⚙️ Configuration Highlights

### 1. Docker Socket Proxy (`traefik.yml`)
```yaml
providers:
  docker:
    endpoint: "tcp://socket-proxy:2375"
    exposedByDefault: false
    network: traefik_net
```

### 2. Failover + Status-Code Retries + Circuit Breaker (`dynamic-resilience.yml`)
```yaml
http:
  middlewares:
    resilient-retry:
      retry:
        attempts: 3
        initialInterval: "100ms"
        status:
          - 502
          - 503
          - 504

    api-circuit-breaker:
      circuitBreaker:
        expression: "ResponseCodeRatio(500, 600, 0, 600) > 0.3"

  services:
    app-failover:
      failover:
        service: primary-svc
        fallback: backup-svc
        healthCheck:
          interval: "5s"
          timeout: "2s"
```

### 3. SPIFFE / SPIRE Workload mTLS (Optional Enterprise Setup)
In `traefik.yml`:
```yaml
spiffe:
  workloadAPIAddr: "unix:///run/spire/sockets/agent.sock"
```
And in dynamic config (`ServersTransport`):
```yaml
http:
  serversTransports:
    spiffe-transport:
      spiffe:
        trustDomain: "spiffe://example.org"
        ids:
          - "spiffe://example.org/ns/default/sa/backend"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, **`curl`**, and host ports **`80`** & **`8080`** free.

**1. Prepare & Start the Hardened Stack**
```bash
cp -a .env.example .env
# Optional: change MY_DOMAIN in .env, then sync dynamic-resilience.yml automatically:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
```

**2. Test Live Failover**
*(Note: This local lab runs `socket-proxy`, `failover`, `circuitBreaker`, and status `retry` cleanly offline; [`set-env.sh`](../../scripts/set-env.sh) syncs `resilient.<MY_DOMAIN>` in [`dynamic-resilience.yml`](./dynamic-resilience.yml) from `.env`. The SPIFFE block above is a reference config for clusters running a SPIRE server.)*

Send a request (it hits `primary-app` and returns `X-Backend-Tier: primary`):
```bash
source .env
curl -s -H "Host: resilient.${MY_DOMAIN}" http://127.0.0.1 | grep -E "Hostname:|X-Backend-Tier:"
```
Now stop `primary-app` and immediately re-run the same command:
```bash
docker stop primary-app
curl -s -H "Host: resilient.${MY_DOMAIN}" http://127.0.0.1 | grep -E "Hostname:|X-Backend-Tier:"
```
**Output Expectation:** Traefik's health check detects `primary-app` is down and automatically serves traffic from `backup-app` (`X-Backend-Tier: fallback`) with zero manual intervention!

**3. 🔍 Inspect in Traefik Dashboard (Watch Live Failover!)**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers**, click **`resilient-router@file`** to see `resilient-retry@file` + `api-circuit-breaker@file` leading into `app-failover@file`.
- Under **HTTP → Services**, inspect **`app-failover@file`** (type `Failover`) and **`primary-svc@file`** / **`backup-svc@file`**—while `primary-app` is stopped, watch `primary-svc@file`'s health check turn **Red** in real time while traffic continues seamlessly via `backup-svc@file`!

**4. Restore Primary & Teardown**
```bash
# Optional: bring primary-app back and watch Traefik fail back to X-Backend-Tier: primary (~5s)
docker start primary-app
sleep 6
source .env
curl -s -H "Host: resilient.${MY_DOMAIN}" http://127.0.0.1 | grep -E "Hostname:|X-Backend-Tier:"

docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config connecting via `tcp://socket-proxy:2375`
- 📄 [`dynamic-resilience.yml`](./dynamic-resilience.yml) — `failover`, `circuitBreaker`, and status-code `retry`
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — `socket-proxy` + `traefik:v3.8.2` + `primary-app` + `backup-app`
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Failover Services](https://doc.traefik.io/traefik/routing/services/)
- [CircuitBreaker Middleware](https://doc.traefik.io/traefik/middlewares/http/circuitbreaker/)
- [Retry Middleware](https://doc.traefik.io/traefik/middlewares/http/retry/)
- [SPIFFE Workload Identity & mTLS](https://doc.traefik.io/traefik/https/spiffe/)
- [Docker Provider Security (Socket Proxy)](https://doc.traefik.io/traefik/providers/docker/)

---

[⬅️ Chapter 19 — Multi-Layer Routing, Tap & Wasm](../19-v38-multilayer-routing-tap-and-wasm/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 21 — Tailscale Zero-Trust](../21-tailscale-integration/README.md)
