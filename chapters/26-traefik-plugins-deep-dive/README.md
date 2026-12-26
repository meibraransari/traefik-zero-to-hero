# 🔌 Chapter 26 — Traefik Plugins Deep Dive (Types, Installation, Local Dev & Debugging)

Traefik ships with dozens of built-in middlewares (`BasicAuth`, `RateLimit`, `StripPrefix`, `Headers`), **but what if you need GeoIP country blocking, Fail2ban auto-banning, CrowdSec WAF, HTTP caching, OIDC login, or custom company auth logic?** Instead of writing Nginx C modules or recompiling Traefik, Traefik lets you load **Plugins** dynamically at runtime.

> 💡 **Before Running CrowdSec or OIDC Plugins:** Earlier chapters like [Chapter 16 (CrowdSec)](../16-plugins-and-crowdsec/README.md), [Chapter 19 (Wasm / Yaegi v2)](../19-v38-multilayer-routing-tap-and-wasm/README.md), and [Chapter 25 (Edge Plugins)](../25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md) *use* plugins. This chapter explains **how Traefik plugins work from scratch**, all plugin types, how to install and cache them properly, how to write your own **100%-offline local plugin**, and how to **debug every common plugin error**.

---

## 👶 Beginner's Explanation (ELI5)
> *Think of Traefik like your smartphone. Built-in middlewares are the default apps pre-installed on the phone. **Traefik Plugins** are the **App Store**—you install extra mini-programs (either from the online catalog or from your own local folder) without rebuilding the entire operating system!*

## 💡 Why Do We Need Plugins?
> - **Zero Recompilation:** Drop in new Go or WebAssembly middleware without maintaining a custom fork of Traefik.
> - **Two Deployment Modes:** Pull verified plugins automatically from GitHub via the **Traefik Plugin Catalog**, or run **100% offline** from disk with **`localPlugins`** on air-gapped servers.
> - **Sandboxed Runtimes:** Plugins run inside **Yaegi (Go interpreter)** or **WebAssembly (`http-wasm`)**, isolating crashes from Traefik's core proxy engine.

---

## 🖼️ Architecture Diagram

![Traefik Plugins Architecture and Lifecycle](../../images/traefik_plugins_lifecycle.jpg)
> **Diagram Explanation:** Plugins follow a strict 3-step lifecycle: (1) Declare the plugin in **Static Config** (`plugins` from Catalog or `localPlugins` from `/plugins-local`), (2) Traefik reads `.traefik.yml` and loads it into **Yaegi v1/v2** or **Wasm**, and (3) You wire it into a router using **Dynamic Config** (`http.middlewares.<name>.plugin.<pluginKey>`).

---

## 🧩 1. All Types of Traefik Plugins

### A. By Purpose (`type:` in `.traefik.yml`)
1. **Middleware Plugins (`type: middleware`) — 95% of all plugins:**
   - Sits between a **Router** and a **Service** just like native middlewares.
   - Can inspect/modify headers, block IPs (`CrowdSec`, `Fail2ban`, `GeoBlock`), verify OIDC JWT tokens (`traefik-oidc-auth`), rewrite bodies, or cache HTTP responses (`Souin`).
2. **Provider Plugins (`type: provider`):**
   - Custom service-discovery engines when your apps don't live in Docker, Swarm, File YAML, or Kubernetes.

### B. By Execution Runtime (`runtime:` / `runtimeVersion:`)

| Runtime | Languages | How It Runs | Best For |
|---|---|---|---|
| **Yaegi v1** *(default)* | Go | Interprets pure Go source files directly at startup | Legacy community plugins |
| **Yaegi v2** *(Traefik `v3.8+`)* | Go | Rebuilt interpreter (`experimental.defaultRuntimeVersion: v2`) with Go generics, `reflect`, full stdlib, execution budgets & panic containment | Modern Go plugins on Traefik `v3.8+` |
| **WebAssembly (`wasm`)** | Rust, Go, C++, AssemblyScript | Runs compiled `.wasm` binary via `http-wasm` (`runtime: wasm` in `.traefik.yml`) | Non-Go teams, heavy crypto/WAF/parsing |

### C. By Installation Source (`plugins` vs. `localPlugins`)

| Mode | Static YAML Key | Needs Internet at Boot? | Disk Folder | Use Case |
|---|---|---|---|---|
| **Catalog / Remote** | `experimental.plugins` | **Yes** *(unless cached in `/plugins-storage`)* | Managed automatically by Traefik | Production CrowdSec, GeoBlock, Fail2ban, OIDC |
| **Local / Offline** | `experimental.localPlugins` | **No (100% Offline)** | `./plugins-local/src/<moduleName>` | Plugin development, air-gapped networks, Chapter 26 lab! |

---

## 🛠️ 2. How to Install Any Traefik Plugin (3 Mandatory Steps)

Every plugin installation splits cleanly into **Static Config** (downloads/loads code at startup) + **Dynamic Config** (turns it on for routes).

### Step 1 — Declare the Plugin in Static Config (`traefik.yml`)
Choose **either** Online Catalog mode **or** Local Offline mode:

```yaml
# OPTION A: Online Plugin Catalog (github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin)
experimental:
  defaultRuntimeVersion: v2   # Optional (v3.8+): runs Yaegi Go plugins on safer v2 runtime
  plugins:
    crowdsec:                 # <-- Plugin KEY name (you pick this!)
      moduleName: "github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin"
      version: "v1.8.4"       # <-- Always pin an exact Git tag!
```

```yaml
# OPTION B: Local / Offline Mode (no internet, no version tag needed)
experimental:
  localPlugins:
    demo-header:              # <-- Plugin KEY name
      moduleName: "github.com/traefik-zero-to-hero/demo-header-plugin"
```

> 💾 **Pro Production Tip (Persist `/plugins-storage` in Docker):**
> When using Online Catalog mode (`experimental.plugins`), mount a Docker volume at `/plugins-storage` so Traefik doesn't re-download GitHub plugin archives on every container restart (and survives temporary GitHub outages):
> ```yaml
> volumes:
>   - "traefik_plugins_storage:/plugins-storage"
> ```

### Equivalent `command:` CLI Flags (If a GitHub Repo Uses CLI Flags)
```yaml
command:
  - "--experimental.defaultruntimeversion=v2"
  - "--experimental.plugins.crowdsec.modulename=github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin"
  - "--experimental.plugins.crowdsec.version=v1.8.4"
```

### Step 2 — Create a Dynamic Middleware (`dynamic-plugin.yml`)
```yaml
http:
  middlewares:
    stamp-headers:            # <-- Middleware name attached to your Router
      plugin:
        demo-header:          # <-- MUST MATCH Step 1's plugin KEY name!
          requestHeaders:
            X-Plugin-Injected: "true"
          responseHeaders:
            X-Powered-By-Plugin: "Traefik-Yaegi-v2"
```

### Step 3 — Attach the Middleware to a Router
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.my-app.middlewares=stamp-headers@file"
```

---

## 💻 3. Anatomy of a Local Plugin (Inside `./plugins-local`)

Look inside [`./plugins-local/src/github.com/traefik-zero-to-hero/demo-header-plugin/`](./plugins-local/src/github.com/traefik-zero-to-hero/demo-header-plugin/)—every local Go plugin needs **exact folder nesting matching `moduleName`** plus 3 files:

```text
./plugins-local/
└── src/
    └── github.com/
        └── traefik-zero-to-hero/
            └── demo-header-plugin/
                ├── .traefik.yml   <-- Plugin manifest (type, import path, runtimeVersion)
                ├── go.mod         <-- Module name (MUST match import & traefik.yml moduleName!)
                └── demo.go        <-- Go middleware: Config, CreateConfig(), New(), ServeHTTP()
```

### Rules Every Beginner Must Know
1. **`import` (`traefik.yml` `moduleName` = `.traefik.yml` `import` = `go.mod` `module`):** If even one character differs, Traefik fails to load the plugin.
2. **External Go Dependencies Must Be Vendored:** Yaegi does **not** run `go get` inside Traefik! If a Go plugin uses 3rd-party packages beyond the Go standard library, they must live inside a `vendor/` folder inside the plugin directory.

---

## 🚀 Demo Time: Run & Modify a Real Local Plugin 100% Offline!

### Prerequisites (Before Starting)
- **100% Offline Local Lab (No internet or domain needed):** Loads our custom Go plugin directly from `./plugins-local`.
- **Docker & Docker Compose v2** running, **`curl`**, and host ports **`80`** & **`8080`** free.

In this lab, we boot Traefik `v3.8.2` loading our custom local Go plugin (`demo-header`) completely offline—no GitHub download required!

**1. Start Traefik (Local Plugin Mode) + `plugin-demo-app`**
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f apps-docker-compose.yml up -d
```

**2. Check Startup Logs to Verify Plugin Loaded**
```bash
docker logs traefik 2>&1 | grep -i plugin
```
*(Should show zero plugin errors—if there were any manifest or path mistakes, Traefik logs them immediately on startup!)*

**3. Test Both Injected Request & Response Headers**
```bash
source .env
curl -i -H "Host: plugin.${MY_DOMAIN}" http://127.0.0.1
```
**Output Expectation:**
- In the **HTTP Response headers** (top of output), you will see:
  `X-Powered-By-Plugin: Traefik-Yaegi-v2`
- In the **`whoami` body** (proving the backend received modified **Request headers**), you will see:
  `X-Plugin-Injected: true`
  `X-Plugin-Source: traefik-local-plugin`

**4. 🔍 Inspect the Plugin in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
1. Scroll down on **Overview** (or click the **Plugins** summary section) — verify **`demo-header`** is listed cleanly.
2. Click **HTTP → Middlewares → `stamp-headers@file`** — confirm Type is **`Plugin`** and status is **Green**.
3. Click **HTTP → Routers → `plugin-demo@docker`** — confirm `stamp-headers@file` is attached cleanly.

**5. Teardown**
```bash
docker compose -f apps-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 🩺 4. Plugin Debugging Playbook (When Something Fails)

| Symptom / Log Error | Root Cause | Exact Fix |
|---|---|---|
| **`no such file or directory` / `module ... not found`** (`localPlugins`) | Wrong folder nesting or missing mount | Mount `./plugins-local:/plugins-local:ro` and place files at `plugins-local/src/<exact moduleName>/`. |
| **Router turns RED (`middleware "x@file" does not exist`)** | Plugin failed at startup OR key mismatch | Check `docker logs traefik`; ensure `http.middlewares.*.plugin.<KEY>` matches `experimental.plugins.<KEY>` exactly. |
| **`plugins` fail to download on startup** | No internet / DNS / GitHub rate-limit | Temporarily switch to `localPlugins` or mount `/plugins-storage` volume with cached archives. |
| **`unknown plugin type` or `import` mismatch** | `.traefik.yml` missing or mismatched | Verify `type: middleware`, valid YAML in `.traefik.yml`, and `import:` matches `go.mod` `module`. |
| **Yaegi runtime error (`package not found` / panic)** | Plugin imports unvendored deps or needs v2 | Vendor deps (`go mod vendor`), enable `experimental.defaultRuntimeVersion: v2`, and set `log.level: DEBUG` in `traefik.yml` to see full stack traces. |

---

## 📁 Included Offline Lab Files

- 📄 [`traefik.yml`](./traefik.yml) — Static config enabling `defaultRuntimeVersion: v2` & `localPlugins`
- 📄 [`dynamic-plugin.yml`](./dynamic-plugin.yml) — Dynamic middleware wiring `plugin.demo-header`
- 🔌 [`plugins-local/.../demo.go`](./plugins-local/src/github.com/traefik-zero-to-hero/demo-header-plugin/demo.go), [`.traefik.yml`](./plugins-local/src/github.com/traefik-zero-to-hero/demo-header-plugin/.traefik.yml), [`go.mod`](./plugins-local/src/github.com/traefik-zero-to-hero/demo-header-plugin/go.mod) — Complete working Go local plugin
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) & [`apps-docker-compose.yml`](./apps-docker-compose.yml) — Offline runnable Compose stacks
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Plugins Official Guide (Yaegi & Wasm)](https://doc.traefik.io/traefik/plugins/)
- [Traefik Plugin Catalog](https://plugins.traefik.io/)
- [Official Demo Plugin Repository (plugindemo)](https://github.com/traefik/plugindemo)

---

> 🎓 **Congratulations — End of Core Curriculum (Chapter 26 Complete)!** You've finished all chapters (`00` → `26`). Want to test your skills with real-world scenarios? Try the optional [🏋️ Challenges & Final Capstone](../../CHALLENGES.md).

[⬅️ Chapter 25 — Ecosystem Power-Ups](../25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md) | [🏠 Master Index](../../README.md)
