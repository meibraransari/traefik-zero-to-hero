# 📊 Chapter 02 — Traefik Dashboard & Live Inspection

Before diving into advanced routing, SSL, and security, you need **X-ray vision** into what Traefik is doing. The built-in **Traefik Dashboard** (rebuilt with a modern React UI in v3.5+ and an expanded Certificates view in v3.7+) lets you visually inspect every EntryPoint, Router, Middleware, Service, and Certificate in real time.

---

## 👶 Beginner's Explanation (ELI5)
> *If Traefik is the receptionist of an office building, the **Dashboard** is the giant live TV monitor behind the reception desk. Every time a new employee (container) walks in or leaves, the screen updates instantly—and if someone's sticky note (label) has a typo, it flashes **RED** and tells you exactly what went wrong!*

## 💡 Why do we need this?
> Instead of guessing why a route returned `404` or `502`, you can open the Dashboard after **every single lab** in this course to verify that Traefik discovered your container, attached your middlewares, and mapped the right backend IP and port.

---

## 🖼️ Dashboard & `api@internal` Architecture

![Traefik Dashboard Architecture](../../images/traefik_dashboard_guide.jpg)
> **Diagram Explanation:** Traefik continuously collects configuration from its enabled providers (Docker labels, File provider `dynamic_conf/*.yml`, EntryPoints, and ACME certificates) and builds a live internal routing graph. The built-in `api@internal` service exposes that live state both as JSON (`/api/*`) and as the interactive React Web UI (`/dashboard/`).

---

## 🔄 How the Traefik Dashboard Works (Workflow)

```
[ Docker Labels / dynamic_conf/*.yml ]
                 │  (Real-time events)
                 ▼
     ┌───────────────────────┐
     │  Traefik Core Engine  │  Builds live Routers, Middlewares, Services
     └───────────┬───────────┘
                 │
                 ▼
     ┌───────────────────────┐
     │     api@internal      │  Internal Traefik service
     └─────┬───────────┬─────┘
           │           │
     (/api/* JSON)  (/dashboard/ React UI)
           │           │
           ▼           ▼
   [ REST API ]   [ Browser UI ]
```

### Dev Lab Mode vs. Production Mode

| Mode | `traefik.yml` Settings | Access URL | When to Use |
|---|---|---|---|
| **Dev Lab Mode** *(used in Chapters 01–07, 09–21)* | `api.dashboard: true`<br>`api.insecure: true` | `http://127.0.0.1:8080/dashboard/` | Local learning & debugging — **no auth or TLS** |
| **Production Mode** *(used in Chapter 08)* | `api.dashboard: true`<br>`api.insecure: false` | `https://traefik.yourdomain.com/dashboard/` | Live internet servers — routed via `api@internal` + HTTPS + BasicAuth / IPAllowList |

> ⚠️ **Two Classic Beginner Gotchas:**
> 1. **Trailing Slash Required:** When using `http://127.0.0.1:8080/dashboard/`, always include the final **`/`** (`/dashboard` without the trailing slash returns `404` unless redirected!).
> 2. **Never leave `api.insecure: true` on a public VPS:** In production (Chapter 08), set `insecure: false` and protect `api@internal` with HTTPS + BasicAuth (or access `:8080` only over an SSH tunnel).

---

## 🧭 Complete Tour of Every Dashboard Page

Once you open `http://127.0.0.1:8080/dashboard/`, here is what every section shows:

### 1. **Overview Page**
- **EntryPoints Cards:** Lists every active listening port (e.g., `web` on `:80`, `websecure` on `:443`, `traefik` on `:8080`).
- **HTTP / TCP / UDP Summary Cards:** Shows total count and status counts (**Success / Warnings / Errors**) across all protocols.
- **Providers & Features:** Confirms which providers (`Docker`, `File`) and features (`Metrics`, `Tracing`, `AccessLog`) are active.

### 2. **HTTP → Routers**
Click **HTTP → Routers** to see every incoming domain/path rule Traefik knows:
- **Status Badge:**
  - 🟢 **Green (Success):** Router, middleware, and service are all valid and active.
  - 🟡 **Yellow (Warning):** Partially working or non-fatal warning.
  - 🔴 **Red (Error):** Broken config (missing middleware, bad rule syntax, missing service) — click the router to see the exact error message!
- **Router Details Page (Click any router row):** Displays a live visual pipeline (**EntryPoints → Router Rule → Middleware Chain → Service**), priority, provider badge (`@docker` or `@file`), and TLS status.

### 3. **HTTP → Services**
Click **HTTP → Services** to inspect where traffic is actually sent:
- Shows service type (`loadBalancer`, `weighted`, `mirroring`, `failover`), provider, and **Servers list** with each container's live Docker bridge IP (e.g., `http://172.18.0.3:80`) and health status.

### 4. **HTTP → Middlewares**
Click **HTTP → Middlewares** to inspect request/response modifiers (`basicauth`, `headers`, `ratelimit`, `redirectscheme`, etc.), their exact active parameters, and which routers use them.

### 5. **TCP & UDP Pages**
Inspect Layer-4 routers and services (databases, Redis, game servers — covered in Chapter 12).

### 6. **Certificates View (Traefik v3.7+)**
Inspect all loaded TLS certificates (both Let's Encrypt ACME and custom mTLS certificates), their domains/SANs, certificate stores, and expiration dates.

### 7. **Built-in REST API (`/api/*`)**
The Dashboard UI is powered by Traefik's built-in JSON API, which you can also query from your terminal:
- `http://127.0.0.1:8080/api/overview` — Global summary
- `http://127.0.0.1:8080/api/http/routers` — All HTTP routers
- `http://127.0.0.1:8080/api/http/services` — All HTTP services & container IPs
- `http://127.0.0.1:8080/api/http/middlewares` — All HTTP middlewares
- *(Tip: Setting `api.debug: true` also enables Go profiling endpoints at `/debug/pprof/` and `/debug/vars`.)*
- *(Subpath hosting: If hosting behind a subpath like `/traefik` in production, set `api.basePath: "/traefik"` with `insecure: false`.)*

### 8. Understanding Provider Suffixes (`@docker`, `@file`, `@internal`)
In the Dashboard, every Router, Middleware, and Service ends with an `@provider` suffix showing **where it came from**:
- **`@docker`** — Auto-discovered from Docker container labels (Chapter 01+).
- **`@file`** — Loaded from `dynamic_conf/*.yml` (Chapter 03+).
- **`@internal`** — Built into Traefik itself (like `api@internal` for the Dashboard or `web-to-websecure@internal` for HTTP→HTTPS redirects).
> 💡 Whenever a Docker label references a middleware defined in a `dynamic_conf` YAML file, you must include its suffix (e.g., `middlewares=sec-headers@file`).

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, `traefik_net` created, and any prior `traefik` container stopped.
- Host ports **`80`** and **`8080`** free (and a web browser or `curl` to inspect `:8080/dashboard/`).

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f apps-docker-compose.yml up -d
```

**2. Test the Routes via `curl`**
```bash
curl -i -H "Host: whoami.example.com" http://127.0.0.1
curl -I -H "Host: nginx.example.com" http://127.0.0.1
```
*(Notice the `X-Lab-Header: Traefik-Dashboard-Demo` response header injected by our sample middleware on `whoami`!)*

**3. 🔍 Inspect in Traefik Dashboard**
Open your browser and go to:
👉 **`http://127.0.0.1:8080/dashboard/`** *(don't forget the trailing `/`!)*

Check these 4 screens to see how Traefik wired everything together:
1. **Overview:** Confirm `EntryPoints` shows `web (:80)` and `traefik (:8080)`, and `Providers` shows `Docker`.
2. **HTTP → Routers:** Confirm `whoami@docker` and `nginx@docker` both show **Green** status. Click **`whoami@docker`** to see the visual pipeline: `web` → `Host(\`whoami.example.com\`)` → `demo-header@docker` → `whoami@docker`.
3. **HTTP → Middlewares:** Click **`demo-header@docker`** to inspect the custom response header configuration live.
4. **HTTP → Services:** Click **`whoami@docker`** under Services to see the live internal Docker IP (`http://172.x.x.x:80`) Traefik discovered automatically!

**4. Query the Live JSON API (Optional CLI Check)**
```bash
curl -s http://127.0.0.1:8080/api/http/routers | python3 -m json.tool
```

**5. Teardown**
```bash
docker compose -f apps-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config enabling `api.dashboard` and `api.insecure`
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik v3.8.2 exposing `:80` and Dashboard `:8080`
- 🐳 [`apps-docker-compose.yml`](./apps-docker-compose.yml) — Sample `whoami` (with middleware) + `nginx` containers to inspect in the UI
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Dashboard UI Guide](https://doc.traefik.io/traefik/operations/dashboard/)
- [Traefik Internal REST API](https://doc.traefik.io/traefik/operations/api/)

---

[⬅️ Chapter 01 — Docker Routing](../01-docker-routing/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 03 — Local IP Routing](../03-local-ip-routing/README.md)
