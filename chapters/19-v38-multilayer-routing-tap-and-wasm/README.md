# 🧩 Chapter 19 — Multi-Layer Routing, Service Middlewares, Tap & Wasm (Traefik v3.8)

Traefik v3.6 through v3.8 ("Salers") introduced major architectural upgrades for complex routing, backend-specific transformations, traffic auditing, and next-generation plugins:

1. **Multi-Layer Routing (`parentRefs`):** Hierarchical parent-child routers where a parent router enforces global auth/enrichment and delegates to child routers.
2. **Service Middlewares:** Attach middlewares directly to a *service* (after weighted/failover selection) instead of only at the router level.
3. **`tap` Middleware (v3.8):** Native HTTP request/response payload tapping that clones live traffic records asynchronously to an audit or analytics service.
4. **Wasm & Yaegi v2 Plugins:** Support for WebAssembly (`http-wasm`) plugins in Rust/Go/C++ alongside Traefik v3.8's rebuilt Yaegi v2 Go plugin engine.

---

## 👶 Beginner's Explanation (ELI5)
> - **Multi-Layer Routing:** *Security checks your badge at the building entrance (Parent Router), stamps your visitor pass with your department, and then internal hallway signs (Child Routers) send you to the right floor.*
> - **Service Middlewares:** *Adding custom instructions for one specific room after the hallway sign already picked it.*
> - **`tap` Middleware:** *A silent security camera that records a copy of both the question and the answer for your audit team without slowing down the visitor.*

## 💡 Why do we need this?
> Eliminates duplicated rules across dozens of routes, enables per-backend header contracts in canary/failover setups, and replaces fragile custom traffic-auditing plugins with a native Traefik v3.8 primitive.

---

## 🖼️ Architecture Diagram

![Traefik v3.8 Multi-Layer Routing, Service Middlewares & Tap](../../images/traefik_v38_multilayer_tap.jpg)
> **Diagram Explanation:** Shows a parent router (`parent-portal`) matching `Host(\`v38.example.com\`)`, delegating via `parentRefs` to child routers (`child-api` with `tap` auditing and `child-web`), and applying a service-level middleware directly on `api-service`.

---

## 🏗️ Multi-Layer Routing + Service Middlewares + Tap Flow

```
[ Request: http://v38.example.com/api ]
                  │
        ┌─────────▼─────────┐
        │   Parent Router   │  Rule: Host(`v38.example.com`)
        │ (Global Auth/Tag) │  Middleware: parent-tag
        └─────────┬─────────┘
                  │  (parentRefs)
        ┌─────────▼─────────┐
        │   Child Router    │  Rule: PathPrefix(`/api`)
        │   (Tap Auditing)  │  Middleware: tap-audit ──(async copy)──▶ [ tap-collector ]
        └─────────┬─────────┘
                  │
        ┌─────────▼─────────┐
        │    api-service    │  Service Middleware: api-tier-header
        └─────────┬─────────┘
                  │
        ┌─────────▼─────────┐
        │  Backend (whoami) │
        └───────────────────┘
```

---

## ⚙️ Configuration Highlights

### 1. Multi-Layer Routing (`parentRefs`) & `tap` Middleware
In [`dynamic-v38-features.yml`](./dynamic-v38-features.yml):
```yaml
http:
  routers:
    parent-portal:
      entryPoints: [web]
      rule: "Host(`v38.example.com`)"
      middlewares: [parent-tag]

    child-api:
      rule: "PathPrefix(`/api`)"
      parentRefs:
        - "parent-portal"
      middlewares:
        - tap-audit
      service: api-service
```

### 2. Service-Level Middlewares
```yaml
  services:
    api-service:
      loadBalancer:
        servers:
          - url: "http://app-api:80"
      middlewares:
        - api-tier-header
```

### 3. WebAssembly (Wasm) Plugins (`traefik.yml`)
Traefik v3 supports `http-wasm` plugins alongside v3.8's rebuilt **Yaegi v2** Go interpreter:
```yaml
experimental:
  plugins:
    my-wasm-plugin:
      moduleName: "github.com/example/my-wasm-plugin"
      version: "v0.1.0"
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, **`curl`**, and host ports **`80`** & **`8080`** free.

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
# Optional: change MY_DOMAIN in .env, then sync dynamic-v38-features.yml automatically:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
```

**2. Test Multi-Layer Routing, Service Middleware & Tap**
*(Note: [`set-env.sh`](../../scripts/set-env.sh) syncs `Host(\`v38.<MY_DOMAIN>\`)` inside [`dynamic-v38-features.yml`](./dynamic-v38-features.yml) from your `.env` automatically.)*
```bash
source .env
curl -s -H "Host: v38.${MY_DOMAIN}" http://127.0.0.1/api
curl -s -H "Host: v38.${MY_DOMAIN}" http://127.0.0.1/
docker logs --tail 25 tap-collector
```
**Output Expectation:**
- `/api` echoes request headers inside `app-api`'s body including **both** `X-Gateway-Layer: parent` (from the parent router) and `X-Backend-Tier: api-service` (from the service middleware)!
- `docker logs --tail 25 tap-collector` shows the cloned request/response audit traffic tapped asynchronously by Traefik v3.8's `tap` middleware!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers**, notice **`parent-portal@file`**, **`child-api@file`**, and **`child-web@file`**—click `child-api@file` to see how it inherits from `parent-portal@file` via `parentRefs` and attaches **`tap-audit@file`**.
- Under **HTTP → Services**, click **`api-service@file`** to see the **Service-level Middleware** (`api-tier-header@file`) attached directly to the service!

**4. Teardown**
```bash
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config for Traefik v3.8.2
- 📄 [`dynamic-v38-features.yml`](./dynamic-v38-features.yml) — Multi-layer `parentRefs`, service middlewares & `tap` middleware
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik v3.8.2 + `app-api` + `app-web` + `tap-collector`
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Routing Overview (Multi-Layer & Service Middlewares)](https://doc.traefik.io/traefik/routing/overview/)
- [HTTP Middlewares Overview](https://doc.traefik.io/traefik/middlewares/overview/)
- [Plugins (Wasm & Yaegi v2)](https://doc.traefik.io/traefik/plugins/)

---

[⬅️ Chapter 18 — Canary & Mirroring](../18-canary-and-mirroring/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 20 — Resilience & Zero-Trust](../20-resilience-failover-spiffe-and-security/README.md)
