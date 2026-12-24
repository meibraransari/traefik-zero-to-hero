# ⚖️ Chapter 18 — Canary Deployments & Traffic Mirroring

Zero-downtime deployments often require **Canary releases** (sending 10% of traffic to a new version) or **Traffic Mirroring** (shadowing 100% of live traffic to a testing server without the user knowing).


---

## 👶 Beginner's Explanation (ELI5)
> *You build a brand new room, but you're not sure if it's safe. Instead of sending everyone there, you send 90% of people to the old room, and 10% to the new one (**Canary**). Or, you magically clone every visitor and send the invisible ghosts to the new room to see if it breaks (**Mirroring**)!*

## 💡 Why do we need this?
> To test massive app updates in production without risking downtime for all your users.

---

## 🖼️ Architecture Diagram

![Canary and Traffic Mirroring Architecture](../../images/traefik_canary_mirroring.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ Traffic Mirroring Flow

```
[ Inbound Request ]
        │
┌───────▼───────┐
│    Traefik    │ ──── 100% of Traffic ────▶ [ V1 App (Live) ]
└───────┬───────┘
        │
        └── (Background Mirror) ───────────▶ [ V2 App (Testing/Shadow) ]
               (Ignores V2 Response)
```

---

## ⚙️ Configuration Setup

### 1. Canary Deployments (Weighted Round Robin)
Send 80% of requests to `app-v1` and 20% to `app-v2`.

```yaml
# dynamic-canary.yml
http:
  services:
    app-canary:
      weighted:
        services:
          - name: app-v1@docker
            weight: 80
          - name: app-v2@docker
            weight: 20
```

### 2. Traffic Mirroring (Shadowing)
Send real traffic to `app-v1`, but mirror a copy of all requests to `app-v2` for testing without affecting the user response.

```yaml
# dynamic-mirror.yml
http:
  services:
    app-mirror:
      mirroring:
        service: app-v1@docker    # The main backend returning the response
        mirrors:
          - name: app-v2@docker   # The shadow backend receiving a copy
            percent: 100          # Mirror 100% of traffic
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, **`curl`**, and host ports **`80`** & **`8080`** free.

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
# Optional: change MY_DOMAIN in .env, then sync dynamic-canary.yml & dynamic-mirror.yml automatically:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f canary-docker-compose.yml up -d
```

**2. Test Canary Traffic Splitting (and Optional Mirroring)**
*(Note: Traefik File Provider YAMLs do not expand `.env` natively, so [`set-env.sh`](../../scripts/set-env.sh) syncs `Host(...)` inside [`dynamic-canary.yml`](./dynamic-canary.yml) and [`dynamic-mirror.yml`](./dynamic-mirror.yml) from `MY_DOMAIN` in `.env`.)*

Spam 10 `curl` requests matching `MY_DOMAIN`:
```bash
source .env
for i in {1..10}; do curl -s -H "Host: app.${MY_DOMAIN}" http://127.0.0.1 | grep Hostname; done
```
**Output Expectation:** Because weights are 9 (`app-v1`) and 1 (`app-v2`), roughly 90% of responses come from `app-v1` and 10% from `app-v2`!

*(To test **Traffic Mirroring**, uncomment `./dynamic-mirror.yml` in `traefik-docker-compose.yml`, restart Traefik, run `docker logs -f app-v2`, and curl `Host: mirror.${MY_DOMAIN}`—users always receive `app-v1`'s response while ~10% of requests silently appear in `app-v2`'s logs!)*

> 💡 **New in Traefik v3.8:** Need to duplicate both requests *and* responses to an audit/analytics service? Check out the new `tap` middleware in [Chapter 19](../19-v38-multilayer-routing-tap-and-wasm/README.md)!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Services**, click **`canary-service@file`** (type `Weighted`) to see the live `9` (`app-v1@docker`) / `1` (`app-v2@docker`) weight distribution bar!
- If you also enable `dynamic-mirror.yml`, inspect **`app-mirror@file`** (type `Mirroring`) showing `app-v1@docker` as primary and `app-v2@docker` receiving `10%` mirrored traffic.

**4. Teardown**
```bash
docker compose -f canary-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with Docker & File providers
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik v3.8.2 stack mounting canary dynamic config
- 📄 [`dynamic-canary.yml`](./dynamic-canary.yml) — Canary weighted routing config
- 📄 [`dynamic-mirror.yml`](./dynamic-mirror.yml) — Traffic mirroring service config
- 🐳 [`canary-docker-compose.yml`](./canary-docker-compose.yml) — Stack with App V1 and App V2 containers
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Weighted Round Robin (WRR) & Traffic Mirroring Services](https://doc.traefik.io/traefik/routing/services/)
- [HTTP Routers Reference](https://doc.traefik.io/traefik/routing/routers/)

---

[⬅️ Chapter 17 — HTTP/3 & Brotli](../17-http3-quic-and-brotli/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 19 — Multi-Layer Routing, Tap & Wasm](../19-v38-multilayer-routing-tap-and-wasm/README.md)
