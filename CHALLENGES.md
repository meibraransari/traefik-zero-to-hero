# 🏋️ Traefik Zero-to-Hero — Practice Lab Challenges

Test your understanding **without looking at the answers first**! Every challenge runs **100% locally** on your machine using `traefik:v3.8.2`, `traefik/whoami`, `nginx`, and the Traefik Dashboard (`http://127.0.0.1:8080/dashboard/`).

> 💡 **Before You Start:** Make sure `traefik_net` exists and no old `traefik` container is running (`./scripts/reset-labs.sh` or `.\scripts\reset-labs.ps1`).

---

## 🗺️ Challenge Roadmap

```mermaid
flowchart LR
    C1["Challenge 1 (Easy)\nTwo Apps on :80"] --> C2["Challenge 2 (Easy)\nPathPrefix + StripPrefix"]
    C2 --> C3["Challenge 3 (Medium)\nPublic / + Auth /admin"]
    C3 --> C4["Challenge 4 (Medium)\n@file + RateLimit"]
    C4 --> C5["Challenge 5 (Debug)\nFix 4 Broken Labels"]
    C5 --> C6["Challenge 6 (Capstone)\nFull Production Stack"]
```

> **Workflow for Every Challenge:** Write your Compose YAML → Start with `docker compose up -d` → Test with `curl` → Confirm **Green** status in `http://127.0.0.1:8080/dashboard/`.

---

## Challenge 1 (Easy): Two Apps on One Port (`80`)
**Goal:** Run Traefik (`traefik:v3.8.2`) plus two separate containers (`site1` running `traefik/whoami` and `site2` running `nginx:alpine`) so that:
- `http://site1.localhost` hits `whoami`
- `http://site2.localhost` hits `nginx`
- Neither `site1` nor `site2` publishes any `ports:` on the host!

<details>
<summary>💡 Hint & ✅ Solution</summary>

**Hint:** Put all 3 services on `traefik_net` (or default Compose network if inside one file), set `exposedByDefault: false` in `traefik.yml`, and give each app a unique router name (`site1`, `site2`).

```yaml
name: challenge-1

services:
  traefik:
    image: traefik:v3.8.2
    ports:
      - "80:80"
      - "8080:8080"
    command:
      - "--api.dashboard=true"
      - "--api.insecure=true"
      - "--providers.docker=true"
      - "--providers.docker.exposedbydefault=false"
      - "--entrypoints.web.address=:80"
    volumes:
      - "/var/run/docker.sock:/var/run/docker.sock:ro"

  site1:
    image: traefik/whoami
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.site1.entrypoints=web"
      - "traefik.http.routers.site1.rule=Host(`site1.localhost`)"

  site2:
    image: nginx:alpine
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.site2.entrypoints=web"
      - "traefik.http.routers.site2.rule=Host(`site2.localhost`)"
```

**Verify:**
```bash
curl -H "Host: site1.localhost" http://127.0.0.1
curl -I -H "Host: site2.localhost" http://127.0.0.1
```

</details>

---

## Challenge 2 (Easy): Single-Domain API Gateway (`PathPrefix` + `StripPrefix`)
**Goal:** Route **one domain** (`api.localhost`) to two different `whoami` services:
- `http://api.localhost/v1/hello` → hits `service-v1` as `GET /hello`
- `http://api.localhost/v2/hello` → hits `service-v2` as `GET /hello`

<details>
<summary>✅ Solution</summary>

```yaml
  service-v1:
    image: traefik/whoami
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.v1.entrypoints=web"
      - "traefik.http.routers.v1.rule=Host(`api.localhost`) && PathPrefix(`/v1`)"
      - "traefik.http.routers.v1.middlewares=strip-v1"
      - "traefik.http.middlewares.strip-v1.stripprefix.prefixes=/v1"

  service-v2:
    image: traefik/whoami
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.v2.entrypoints=web"
      - "traefik.http.routers.v2.rule=Host(`api.localhost`) && PathPrefix(`/v2`)"
      - "traefik.http.routers.v2.middlewares=strip-v2"
      - "traefik.http.middlewares.strip-v2.stripprefix.prefixes=/v2"
```

**Verify:** Look for `GET /hello HTTP/1.1` and different `Hostname:` values in:
```bash
curl -H "Host: api.localhost" http://127.0.0.1/v1/hello
curl -H "Host: api.localhost" http://127.0.0.1/v2/hello
```

</details>

---

## Challenge 3 (Medium): Public Home `/` + Password-Protected `/admin`
**Goal:** Using a single `whoami` container on `portal.localhost`:
- Visiting `http://portal.localhost/` succeeds with `200 OK` (no password).
- Visiting `http://portal.localhost/admin` requires BasicAuth (`admin` / `password` → `401` without auth, `200` with `-u admin:password`).

<details>
<summary>💡 Hint & ✅ Solution</summary>

**Hint:** Define **two routers** on the same container (`portal-public` and `portal-admin`), explicitly attach `.service=portal-svc` to both, and remember `$$` escaping in Docker Compose!

```yaml
  portal:
    image: traefik/whoami
    labels:
      - "traefik.enable=true"
      - "traefik.http.services.portal-svc.loadbalancer.server.port=80"

      # Router 1: Public root
      - "traefik.http.routers.portal-public.entrypoints=web"
      - "traefik.http.routers.portal-public.rule=Host(`portal.localhost`)"
      - "traefik.http.routers.portal-public.service=portal-svc"

      # Router 2: Protected /admin (longer rule automatically gets higher priority!)
      - "traefik.http.routers.portal-admin.entrypoints=web"
      - "traefik.http.routers.portal-admin.rule=Host(`portal.localhost`) && PathPrefix(`/admin`)"
      - "traefik.http.routers.portal-admin.service=portal-svc"
      - "traefik.http.routers.portal-admin.middlewares=admin-auth"
      - "traefik.http.middlewares.admin-auth.basicauth.users=admin:$$apr1$$traefik1$$3.fGvNeQuHhS75X988ri11"
```

**Verify:**
```bash
curl -i -H "Host: portal.localhost" http://127.0.0.1/          # -> 200 OK
curl -i -H "Host: portal.localhost" http://127.0.0.1/admin     # -> 401 Unauthorized
curl -i -u admin:password -H "Host: portal.localhost" http://127.0.0.1/admin # -> 200 OK
```

</details>

---

## Challenge 4 (Medium): Combine `@file` Middleware + Docker Label + RateLimit
**Goal:** Define a `security-headers` middleware inside a File Provider YAML (`dynamic_conf/headers.yml`), and attach **both** `security-headers@file` and a Docker-label `rateLimit` (`average=5`, `burst=2`) to a `whoami` container!

<details>
<summary>✅ Solution</summary>

1. In `dynamic_conf/headers.yml`:
```yaml
http:
  middlewares:
    security-headers:
      headers:
        contentTypeNosniff: true
        frameDeny: true
        customResponseHeaders:
          X-Powered-By: ""
```

2. On the container:
```yaml
    labels:
      - "traefik.enable=true"
      - "traefik.http.routers.guarded.entrypoints=web"
      - "traefik.http.routers.guarded.rule=Host(`guarded.localhost`)"
      - "traefik.http.routers.guarded.middlewares=security-headers@file,local-limit"
      - "traefik.http.middlewares.local-limit.ratelimit.average=5"
      - "traefik.http.middlewares.local-limit.ratelimit.burst=2"
```

**Verify:** Open `http://127.0.0.1:8080/dashboard/` → **HTTP → Routers → `guarded@docker`** and confirm both `security-headers@file` and `local-limit@docker` appear in the middleware chain!

</details>

---

## Challenge 5 (Debug): Spot & Fix 4 Bugs Without Running Docker!
Read this broken service snippet and find **all 4 Traefik bugs** before checking the solution:

```yaml
  broken-app:
    image: portainer/portainer-ce:latest
    labels:
      - "traefik.http.routers.app.entrypoints=web"
      - "traefik.http.routers.app.rule=Host('portainer.example.com')"
      - "traefik.http.routers.app.middlewares=sec-headers"
```

<details>
<summary>✅ Answers (4 Bugs)</summary>

1. **Missing `traefik.enable=true`:** With `exposedByDefault: false`, Traefik ignores this container completely (`404`).
2. **Single quotes in `Host('portainer.example.com')`:** Traefik v3 rules require backticks ``Host(`portainer.example.com`)`` — single quotes cause a **Red** router error!
3. **Missing `@file` on `sec-headers` (if defined in `dynamic_conf`) or undefined middleware:** If `sec-headers` is in `dynamic_conf/*.yml`, it must be `sec-headers@file`; otherwise the router turns **Red** (`middleware does not exist`).
4. **Missing Portainer port `9000`:** `portainer/portainer-ce` listens on port `9000` (and `8000`), not `80` — without `traefik.http.services.app.loadbalancer.server.port=9000`, requests fail with `502 Bad Gateway`!

</details>

---

## Challenge 6 (Final Capstone — Hard): Build a Production Micro-Platform
**Goal (Portfolio / Interview Ready):** Combine **6 real-world Traefik components** in one standalone Compose + File Provider project on `http://127.0.0.1`:
1. **Traefik `v3.8.2`** with Dashboard (`:8080`), `/ping` endpoint enabled, `exposedByDefault: false`, and **Prometheus metrics** enabled (`metrics.prometheus: true`).
2. **Weighted Canary Service (`@file`):** Split `http://shop.localhost` traffic **80% to `app-v1`** and **20% to `app-v2`** (`whoami` containers).
3. **API Gateway Path Routing (`PathPrefix` + `StripPrefix`):** Route `http://shop.localhost/api/...` with `/api` stripped before hitting `api-backend`.
4. **Reusable Security & Rate-Limit Middlewares (`@file`):** Inject `X-Content-Type-Options: nosniff` + `X-Frame-Options: DENY` headers on all routes, and cap bursts with `rateLimit`.
5. **Protected Metrics / Admin Endpoint:** Require **BasicAuth** on `http://shop.localhost/admin`!

<details>
<summary>✅ Capstone Grading Checklist & Reference Architecture</summary>

### Verification Checklist
- [ ] `curl -s http://127.0.0.1:8080/ping` returns **`OK`** (`200`)
- [ ] `curl -s http://127.0.0.1:8080/metrics` outputs Prometheus `traefik_*` counters
- [ ] `for i in $(seq 1 10); do curl -s -H "Host: shop.localhost" http://127.0.0.1 | grep Hostname; done` hits both `app-v1` (~8x) and `app-v2` (~2x)
- [ ] `curl -s -H "Host: shop.localhost" http://127.0.0.1/api/users` reaches `api-backend` with `GET /users HTTP/1.1`
- [ ] `curl -I -H "Host: shop.localhost" http://127.0.0.1` includes `X-Content-Type-Options: nosniff` and `X-Frame-Options: DENY`
- [ ] `curl -i -H "Host: shop.localhost" http://127.0.0.1/admin` returns `401 Unauthorized` without credentials

### Reference `dynamic.yml`
```yaml
http:
  middlewares:
    sec-headers:
      headers:
        contentTypeNosniff: true
        frameDeny: true
    api-strip:
      stripPrefix:
        prefixes: ["/api"]
    rate-guard:
      rateLimit:
        average: 20
        burst: 10
    admin-auth:
      basicAuth:
        users:
          - "admin:$apr1$traefik1$3.fGvNeQuHhS75X988ri11" # password: password

  services:
    shop-canary:
      weighted:
        services:
          - name: shop-v1@docker
            weight: 80
          - name: shop-v2@docker
            weight: 20

  routers:
    shop-canary-router:
      entryPoints: ["web"]
      rule: "Host(`shop.localhost`)"
      service: shop-canary
      middlewares: ["sec-headers", "rate-guard"]
```
*(Pair this with `traefik.yml` enabling `ping: { entryPoint: traefik }` and `metrics.prometheus: {}`, plus your `shop-v1`, `shop-v2`, `api-backend`, and `/admin` router labels in `docker-compose.yml`!)*

</details>

---

[🏠 Back to Master Index](./README.md) | [📖 Beginner's Glossary](./GLOSSARY.md) | [⚡ Master Cheat Sheet](./chapters/11-quick-reference-and-cheat-sheet/CHEAT_SHEET.md)
