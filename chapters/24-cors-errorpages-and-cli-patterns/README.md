# 🧩 Chapter 24 — Web Middlewares (CORS, RedirectRegex, ErrorPages, InFlightReq) & CLI Patterns

To round out your Traefik mastery against real-world GitHub production stacks, this chapter covers **four widely used web middlewares** plus **how to read CLI-flag-based Traefik repositories**, **Docker Swarm**, **KV Providers**, and **Local Plugin Development**.

---

## 👶 Beginner's Explanation (ELI5)
> - **CORS:** *The receptionist tells the browser, "Yes, `localhost:3000` is allowed to fetch data from `api.example.com`."*
> - **RedirectRegex:** *Automatically changes `www.example.com` to `example.com` so you never maintain two duplicate sites.*
> - **InFlightReq:** *Only lets 10 people squeeze through the doorway at the exact same instant (`429` if crowded).*
> - **Errors Middleware:** *If a room inside is temporarily broken (`502`) or missing (`404`), shows visitors a friendly custom HTML page instead of a harsh raw error.*

## 💡 Why do we need this?
> Nearly every React/Vue/Next.js project needs **CORS**; public websites need **`www` → apex** redirects and **custom error pages**; and many Traefik GitHub repos configure Traefik via **`command:` CLI flags** instead of `traefik.yml`—so learning the translation unlocks every Traefik example online.

---

## 🖼️ Architecture Diagram

![Traefik Web Middlewares, Error Pages and CLI Patterns](../../images/traefik_web_middlewares_cli.jpg)
> **Diagram Explanation:** Shows how CORS, `RedirectRegex`, `InFlightReq`, and `Errors` middlewares protect backend APIs and serve custom error pages, alongside how `traefik.yml` maps 1:1 to `command:` CLI flags.

---

## ⚙️ Configuration Highlights

### 1. CORS Headers (`dynamic-web-middlewares.yml`)
Allow your frontend SPA (`http://localhost:3000` or `https://app.example.com`) to call your API without browser CORS errors:
```yaml
http:
  middlewares:
    cors-headers:
      headers:
        accessControlAllowMethods: ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
        accessControlAllowHeaders: ["Authorization", "Content-Type"]
        accessControlAllowOriginList: ["https://app.example.com", "http://localhost:3000"]
        accessControlMaxAge: 3600
        addVaryHeader: true
```

### 2. Canonical `www` → Apex Redirect (`redirectRegex`) & Path Rewrites
```yaml
    www-redirect:
      redirectRegex:
        regex: "^https?://www\\.(.+)"
        replacement: "https://${1}"
        permanent: true
```
*(Other path middlewares you'll see in the wild: `addPrefix: { prefix: "/v1" }` and `replacePathRegex: { regex: "^/old/(.*)", replacement: "/new/$1" }`.)*

### 3. Concurrency Cap (`inFlightReq`) & Custom Error Pages (`errors`)
```yaml
    limit-concurrent:
      inFlightReq:
        amount: 10

    custom-errors:
      errors:
        status: ["404", "502-504"]
        service: error-page-svc@docker
        query: "/{status}.html"
```

### 4. Reading Any GitHub Repo: `traefik.yml` vs. `command:` CLI Flags
Many Traefik repos on GitHub configure static settings using Docker Compose `command:` flags instead of `traefik.yml`. **They are 100% identical**—YAML dots just become `--section.key=value`:

| `traefik.yml` (Used in This Course) | Equivalent `command:` CLI Flag |
|---|---|
| `api.dashboard: true` / `api.insecure: true` | `--api.dashboard=true` / `--api.insecure=true` |
| `entryPoints.web.address: ":80"` | `--entrypoints.web.address=:80` |
| `providers.docker.exposedByDefault: false` | `--providers.docker=true` `--providers.docker.exposedbydefault=false` |
| `providers.file.directory: "/dynamic_conf"` | `--providers.file.directory=/dynamic_conf` `--providers.file.watch=true` |
| `log.level: INFO` | `--log.level=INFO` |

### 5. Bonus Enterprise & Plugin Dev Patterns
- **Docker Swarm (`providers.swarm`):** In Traefik v3, Swarm moved from `providers.docker.swarmMode` to `providers.swarm` (reads `deploy.labels` on Swarm Services).
- **KV Providers (`Consul` / `etcd` / `Redis`):** Store dynamic routers/middlewares in a distributed key-value store for multi-instance Traefik clusters.
- **Local Plugin Testing (`/plugins-local`):** Mount `./my-plugin:/plugins-local/src/github.com/you/my-plugin` and declare `experimental.localPlugins` in `traefik.yml` to test Go/Wasm plugins offline before publishing.

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, **`curl`**, and host ports **`80`** & **`8080`** free.

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
# Optional: change MY_DOMAIN in .env, then sync dynamic-web-middlewares.yml automatically:
../../scripts/set-env.sh         # Windows PowerShell: ..\..\scripts\set-env.ps1
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f apps-docker-compose.yml up -d
```

**2. Test CORS Preflight (`OPTIONS`) & Custom Error Pages**
```bash
source .env

# Test CORS preflight response headers:
curl -i -X OPTIONS \
  -H "Host: spa-api.${MY_DOMAIN}" \
  -H "Origin: http://localhost:3000" \
  -H "Access-Control-Request-Method: POST" \
  http://127.0.0.1

# Test Custom 502 Error Page by stopping the backend temporarily:
docker stop spa-api
curl -i -H "Host: spa-api.${MY_DOMAIN}" http://127.0.0.1
docker start spa-api
```
**Output Expectation:**
- The `OPTIONS` request returns `Access-Control-Allow-Origin: http://localhost:3000` and `Access-Control-Allow-Methods: GET,POST,PUT,DELETE,OPTIONS`.
- While `spa-api` is stopped, Traefik's `errors` middleware intercepts the `502` and returns our custom HTML error page from `error-page-service`!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Middlewares**, inspect **`cors-headers@file`**, **`www-redirect@file`**, **`limit-concurrent@file`**, and **`custom-errors@file`**.
- Under **HTTP → Routers**, click **`spa-api@docker`** to see `custom-errors@file`, `cors-headers@file`, and `limit-concurrent@file` chained together!

**4. Teardown**
```bash
docker compose -f apps-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with Docker & File providers + Dashboard `:8080`
- 📄 [`dynamic-web-middlewares.yml`](./dynamic-web-middlewares.yml) — CORS, `redirectRegex`, `inFlightReq`, and `errors` middlewares
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik v3.8.2 stack
- 🐳 [`apps-docker-compose.yml`](./apps-docker-compose.yml) — `spa-api` + `error-page-service` (`nginx:alpine`)
- 📄 [`error-pages/502.html`](./error-pages/502.html) & [`error-pages/404.html`](./error-pages/404.html) — Custom HTML error pages
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Headers & CORS Middleware](https://doc.traefik.io/traefik/middlewares/http/headers/)
- [RedirectRegex Middleware](https://doc.traefik.io/traefik/middlewares/http/redirectregex/)
- [Errors (Custom Error Pages) Middleware](https://doc.traefik.io/traefik/middlewares/http/errors/)
- [InFlightReq Middleware](https://doc.traefik.io/traefik/middlewares/http/inflightreq/)
- [Docker Swarm & Redis Providers](https://doc.traefik.io/traefik/providers/swarm/)

---

[⬅️ Chapter 23 — K8s Gateway API & NGINX Migration](../23-kubernetes-gateway-api-and-nginx-migration/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 25 — Ecosystem Power-Ups](../25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md)
