# 💡 Chapter 00 — What is Traefik & How to Use It

Traefik is a modern HTTP reverse proxy and load balancer made to deploy microservices with ease. It simplifies networking by automatically discovering the right configuration for your services based on the platform you run them on (Docker, Kubernetes, Swarm, etc.).


---

## 👶 Beginner's Explanation (ELI5)
> *Think of Traefik as the **receptionist** at a massive office building. When a visitor (web request) arrives and asks for "Alice in Accounting" (app.example.com), Traefik looks at the directory and instantly points them to exactly the right room (Docker container).*

## 💡 Why do we need this?
> Without Traefik, you would have to manually open a port on your router (like 8080, 8081, 8082) for every single app you host, making URLs ugly and hard to remember.

---

---

## 🖼️ Architectural Overview

![Traefik Core Concepts](../../images/traefik_core_concepts.jpg)
> **Diagram Explanation:** This diagram highlights the core concepts of Traefik. It shows how EntryPoints (ports) pass traffic to Routers (which apply rules based on domains), which then hand off to Middlewares (for logic like authentication) before finally being sent to Services (which load balance across your actual containers).

---

## 🏗️ The 4 Core Building Blocks (+ Providers) of Traefik

Traefik processes every incoming request through four sequential stages, fed continuously by **Providers**:

```
               ┌────────────────────────────────────┐
               │  Providers (Docker, File, K8s...)  │ ◀── Auto-discovers config
               └─────────────────┬──────────────────┘
                                 │ (Generates dynamically)
                                 ▼
[ Incoming Request (Port 80/443) ]
               │
      ┌────────▼────────┐
      │   EntryPoint    │ (Listens on ports, e.g. web :80 / websecure :443)
      └────────┬────────┘
               │
      ┌────────▼────────┐
      │     Router      │ (Matches rules: Host(`api.app.com`), TLS termination)
      └────────┬────────┘
               │
      ┌────────▼────────┐
      │   Middleware    │ (Modifies request: Auth, StripPrefix, RateLimit)
      └────────┬────────┘
               │
      ┌────────▼────────┐
      │    Service      │ (Round-Robin load balances to healthy instances)
      └────────┬────────┘
               │
     ┌─────────┴─────────┐
     ▼                   ▼
[ Backend 1 ]       [ Backend 2 ] (Your running Docker containers or LAN IPs)
```

0. **Providers (The Discovery Engine):** Connectors (`docker`, `file`, `kubernetesCRD`, `kubernetesGateway`) that watch your infrastructure and feed dynamic routing rules into Traefik automatically.
1. **EntryPoints:** The network ports Traefik listens on (e.g., `web` on `:80` for HTTP, `websecure` on `:443` for HTTPS, or custom TCP/UDP ports).
2. **Routers:** Analyze incoming requests (domains, paths, headers, methods) using rules, optionally terminate **TLS (HTTPS)**, and decide which Service handles the request. *(When rules overlap, higher `.priority` or longer rule wins.)*
3. **Middlewares:** Optional building blocks chained between a Router and a Service to modify requests or responses (BasicAuth, StripPrefix, RateLimit, Redirect, Security Headers).
4. **Services:** Forward requests to actual backend containers or external LAN IPs, handling **Round-Robin Load Balancing** across multiple replicas and active **Health Checks**.

---

## 🔌 Types of Traefik Providers (All Discovery Engines)

![Traefik Provider Types Overview](../../images/traefik_providers_overview.jpg)
> **Diagram Explanation:** Providers are Traefik's built-in connectors that watch your infrastructure and generate dynamic Routers, Middlewares, and Services automatically. Each provider creates its own `@provider` namespace.

| Category | Provider (`traefik.yml`) | How It Discovers Routes | Namespace | Where Covered in This Course |
|---|---|---|---|---|
| **Container Engine** | `providers.docker` | Watches `/var/run/docker.sock` (or `docker-socket-proxy`) for container `labels:` | `@docker` | [Ch 01](../01-docker-routing/README.md), [Ch 20](../20-resilience-failover-spiffe-and-security/README.md) |
| **Container Cluster** | `providers.swarm` | Watches Docker Swarm API for `deploy.labels` on Swarm services | `@swarm` | [Ch 24](../24-cors-errorpages-and-cli-patterns/README.md) |
| **Dynamic Files** | `providers.file` | Watches YAML/TOML files (`dynamic_conf/*.yml`, `watch: true`) for LAN IPs, TLS, & shared middlewares | `@file` | [Ch 03](../03-local-ip-routing/README.md), [Ch 09](../09-advanced-configuration/README.md), [Ch 15](../15-custom-ssl-and-mtls/README.md), [Ch 18–20](../18-canary-and-mirroring/README.md) |
| **Kubernetes CRDs** | `providers.kubernetesCRD` | Watches `IngressRoute` & `Middleware` (`traefik.io/v1alpha1`) | `@kubernetescrd` | [Ch 22](../22-kubernetes-ingressroute/README.md) |
| **Kubernetes Gateway / Ingress** | `providers.kubernetesGateway`<br>`providers.kubernetesIngress`<br>`providers.kubernetesIngressNGINX` | Watches Gateway API (`Gateway`, `HTTPRoute`), standard `Ingress`, and legacy `ingress-nginx` annotations | `@kubernetesgateway`<br>`@kubernetes`<br>`@kubernetesingressnginx` | [Ch 23](../23-kubernetes-gateway-api-and-nginx-migration/README.md) |
| **Key-Value Stores** | `providers.consul` / `etcd` / `redis` | Watches dynamic keys (`/traefik/http/routers/...`) in distributed KV stores | `@consul` / `@etcd` / `@redis` | [Ch 24](../24-cors-errorpages-and-cli-patterns/README.md), [Ch 25](../25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md) |
| **Cloud & Schedulers** | `providers.ecs` / `providers.nomad` | Queries AWS ECS task metadata or HashiCorp Nomad service catalog tags | `@ecs` / `@nomad` | Reference (Enterprise Cloud) |
| **Built-In Internal** | *(automatic)* | Exposes Traefik's own Dashboard/API (`api@internal`) & EntryPoint redirects (`web-to-websecure@internal`) | `@internal` | [Ch 02](../02-traefik-dashboard/README.md), [Ch 06](../06-http-to-https-redirect/README.md), [Ch 08](../08-production-ready-stack/README.md) |

> 💡 **Cross-Provider Rule (`name@provider`):**
> Because every provider has its own namespace, you can mix providers freely—for example, define reusable `sec-headers` in a File Provider YAML and attach it to a Docker container using `traefik.http.routers.myapp.middlewares=sec-headers@file`!

---

## 🧩 Complete Traefik Component Map (Everything Under the Hood)

Beginners often think Traefik is *only* HTTP Routers + Middlewares + LoadBalancer. In reality, Traefik v3.8 has a complete modular architecture covering **all protocol layers, traffic shaping, outbound transports, TLS, operations, observability, and custom plugins**.

![Complete Traefik Component Map](../../images/traefik_all_components_map.jpg)
> **Diagram Explanation:** Every request travels left-to-right from **EntryPoints** (network ports) &rarr; **Routers & TLS** &rarr; **Middlewares & Plugins** &rarr; **Services** &rarr; **ServersTransport** &rarr; your **Backends**, while **Providers**, **Operations**, and **Observability** run alongside to configure, expose, and monitor Traefik itself.

### 1. The 3 Protocol Stacks (`http`, `tcp`, `udp`)
Traefik is not just an HTTP web proxy — it routes three separate network protocol stacks, each with its own routers, middlewares, and services:

| Stack | Label / YAML Prefix | Common Use Cases | Key Features | Where Covered |
|---|---|---|---|---|
| **HTTP / HTTPS** | `http.*` | Websites, REST APIs, gRPC, WebSockets, **HTTP/3 (QUIC)** | Path/Host rules, Auth, Redirects, Compression | [Ch 01](../01-docker-routing/README.md), [Ch 04](../04-middlewares-basicauth/README.md), [Ch 17](../17-http3-quic-and-brotli/README.md) |
| **TCP** | `tcp.*` | PostgreSQL, Redis, SSH, MQTT, encrypted non-HTTP | Matches on **`HostSNI(...)`**, supports **TLS Passthrough** | [Ch 12](../12-tcp-udp-routing/README.md) |
| **UDP** | `udp.*` | DNS, WireGuard VPN, game servers | Port-based forwarding (`:port/udp` EntryPoint) | [Ch 12](../12-tcp-udp-routing/README.md) |

> 💡 **EntryPoint Defaults & Graceful Shutdown (`entryPoints.*`):**
> You can attach defaults directly to an EntryPoint so every router inherits them automatically — such as `http.redirections` (Ch 06), default `http.tls` (Ch 09), `http3` (Ch 17), or `transport.lifeCycle.graceTimeout` so Traefik finishes active requests before shutting down cleanly during upgrades.

---

### 2. All 4 Service Types (`http.services.*`)
A **Service** does more than simple round-robin across servers — Traefik supports four service patterns plus v3.8 layered routing:

| Service Type | What It Does | Key Options / Strategies | Where Covered |
|---|---|---|---|
| **1. `loadBalancer`** | Sends requests to backend container/IP instances | Strategies: `wrr` (default), `p2c`, `hrw`, `leasttime`; plus `sticky` cookies & `healthCheck` | [Ch 01](../01-docker-routing/README.md), [Ch 03](../03-local-ip-routing/README.md), [Ch 09](../09-advanced-configuration/README.md) |
| **2. `weighted`** | Splits traffic across multiple distinct services by weight % | Ideal for **Canary / Blue-Green** rollouts (e.g., 90% `v1`, 10% `v2`) | [Ch 18](../18-canary-and-mirroring/README.md) |
| **3. `mirroring`** | Clones a % of live requests asynchronously to a shadow service | Client still gets the primary response; zero impact testing (`percent`) | [Ch 18](../18-canary-and-mirroring/README.md) |
| **4. `failover`** | Switches from a `main` service to a `fallback` service automatically | Triggered by active `healthCheck` status for High Availability | [Ch 20](../20-resilience-failover-spiffe-and-security/README.md) |

*(New in Traefik v3.6–v3.8: **Service Middlewares** `service.middlewares` and multi-layer **`parentRefs`** routing — covered in [Chapter 19](../19-v38-multilayer-routing-tap-and-wasm/README.md)!)*

---

### 3. TLS & Certificate Components (`certificatesResolvers` & `tls.*`)
SSL/HTTPS in Traefik is split into four clean pieces — plus three ways TLS can flow:

| Component | Config Type | Role | Where Covered |
|---|---|---|---|
| **`certificatesResolvers`** | Static (`traefik.yml`) | Automatically fetches & renews certs via ACME (Let's Encrypt **HTTP-01**, **DNS-01**, **TLS-ALPN-01**) or **Tailscale** | [Ch 05](../05-letsencrypt-http-challenge/README.md), [Ch 07](../07-letsencrypt-dns-challenge-cloudflare/README.md), [Ch 21](../21-tailscale-integration/README.md) |
| **`tls.certificates`** | Dynamic (`dynamic_conf`) | Manually loads custom `.crt`/`.key` certificates (corporate/internal CA) | [Ch 15](../15-custom-ssl-and-mtls/README.md) |
| **`tls.stores.default`** | Dynamic (`dynamic_conf`) | Defines the global fallback certificate when a client connects without a matching SNI domain | [Ch 15](../15-custom-ssl-and-mtls/README.md) |
| **`tls.options`** | Dynamic (`dynamic_conf`) | Enforces TLS 1.2/1.3 versions, cipher suites, `sniStrict`, and **Mutual TLS (`clientAuth`)** | [Ch 09](../09-advanced-configuration/README.md), [Ch 15](../15-custom-ssl-and-mtls/README.md) |

- **3 TLS Modes Beginners Should Know:**
  1. **TLS Termination (Most Common):** Client &harr; HTTPS &harr; **Traefik decrypts** &harr; plain HTTP &harr; Backend container.
  2. **TLS Passthrough (TCP):** Client &harr; encrypted TLS passes *untouched* through `tcp.routers` (`tls.passthrough: true`) &rarr; Backend decrypts it (Ch 12).
  3. **End-to-End Re-Encryption:** Client &harr; HTTPS &harr; Traefik &harr; HTTPS (`server.scheme=https` + `ServersTransport`) &harr; HTTPS Backend.

#### Example: End-to-End Re-Encryption (`Client ↔ HTTPS ↔ Traefik ↔ HTTPS ↔ Backend`)
Use this when your backend app (e.g., an internal API, MinIO, or Cockpit) **only speaks HTTPS** and has its own self-signed or internal-CA certificate:

1. **Define a `ServersTransport` in `dynamic_conf/transport.yml`** (how Traefik trusts the backend's HTTPS cert):
```yaml
http:
  serversTransports:
    # Option A (Recommended): Verify backend cert using your internal CA
    backend-https-ca:
      serverName: "internal-api.corp.local"
      rootCAs:
        - "/certs/internal-ca.crt"

    # Option B (Dev / Self-Signed Backend Only): Skip backend cert verification
    backend-https-insecure:
      insecureSkipVerify: true
```

2. **Attach `tls` + `server.scheme=https` + `serverstransport` on your backend container:**
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.secure-api.entrypoints=websecure"
  - "traefik.http.routers.secure-api.rule=Host(`api.example.com`)"
  - "traefik.http.routers.secure-api.tls.certresolver=lets-encr"   # Leg 1: Browser <-> Traefik (Public HTTPS)
  - "traefik.http.services.secure-api.loadbalancer.server.port=8443"
  - "traefik.http.services.secure-api.loadbalancer.server.scheme=https"                  # Leg 2 uses HTTPS!
  - "traefik.http.services.secure-api.loadbalancer.serverstransport=backend-https-ca@file"
```
> 🔒 **How It Works:** Traefik terminates the public Let's Encrypt certificate from the browser, inspects headers/middlewares cleanly, and then opens a **fresh encrypted TLS connection** to `container:8443` validated by `backend-https-ca@file`.

---

### 4. Outbound Transport (`ServersTransport` — Traefik &rarr; Backends)
While **EntryPoints** control the *front door* (Client &rarr; Traefik), **`http.serversTransports` / `tcp.serversTransports`** control the *back door* (Traefik &rarr; Backend containers/servers):
- **`insecureSkipVerify: true`** — Trusts a backend's self-signed HTTPS certificate internally.
- **`rootCAs` & `certificates`** — Verifies custom backend CAs or presents a client cert from Traefik to the backend.
- **`forwardingTimeouts`** — Controls `dialTimeout`, `responseHeaderTimeout`, `idleConnTimeout`, and HTTP/2 `readIdleTimeout` / `pingTimeout`.
- **Zero-Trust Identity (`spiffe`)** — Enables automatic **SPIFFE/SPIRE** mTLS between Traefik and backend workloads ([Ch 20](../20-resilience-failover-spiffe-and-security/README.md)).

---

### 5. Operations & Control Components (`api`, `ping`, `global`)
Traefik includes built-in components to monitor and manage Traefik itself:
- **`api` (`api@internal`):** Powers the **Traefik Dashboard UI** and read-only JSON REST API (`/api/rawdata`, `/api/http/routers`). Use `insecure: true` only in local labs ([Ch 02](../02-traefik-dashboard/README.md)); always protect it with HTTPS + auth in production ([Ch 08](../08-production-ready-stack/README.md)).
- **`ping` (`ping@internal`):** Exposes a lightweight `/ping` endpoint (`200 OK`) so Docker `HEALTHCHECK`, cloud Load Balancers (AWS ALB/NLB), or HAProxy/Keepalived know Traefik is alive and ready (`entryPoint`, `manualRouting`).
- **`global`:** Controls Traefik-wide options such as `checkNewVersion` and `sendAnonymousUsage`.

---

### 6. Observability Pillars (`log`, `accessLog`, `metrics`, `tracing`)
Instead of guessing why a request failed, Traefik exposes 4 observability components ([Ch 10](../10-troubleshooting-and-diagnostics/README.md), [Ch 13](../13-observability-metrics-tracing/README.md)):
1. **`log` (Traefik Process Log):** Traefik's own startup messages, provider errors, and ACME SSL events (`level: INFO` or `DEBUG`).
2. **`accessLog` (Per-Request HTTP Log):** Records every incoming client request (IP, path, status code, duration, chosen router/service) in CLF or JSON format.
3. **`metrics`:** Exports real-time traffic counters and latency histograms to **Prometheus**, **OpenTelemetry (OTLP)**, Datadog, InfluxDB v2, or StatsD.
4. **`tracing`:** Captures distributed end-to-end request spans via **OpenTelemetry**, Jaeger, Zipkin, or Datadog — and can even be toggled per router with `observability: { metrics, accessLogs, tracing }`.

---

### 7. Plugin Engine (`experimental.plugins` & `localPlugins`)
Want custom logic that isn't built into Traefik? Extend Traefik dynamically using two sandboxed runtimes ([Ch 16](../16-plugins-and-crowdsec/README.md), [Ch 19](../19-v38-multilayer-routing-tap-and-wasm/README.md), **[Ch 26 Plugins Deep Dive](../26-traefik-plugins-deep-dive/README.md)**):
- **Yaegi (Go Interpreter — `v1` & `v2`):** Runs Go middleware plugins at runtime without recompiling Traefik (e.g., CrowdSec bouncer in Ch 16). Traefik `v3.8+` adds **Yaegi v2** (`defaultRuntimeVersion: v2`) with memory/execution guardrails.
- **WebAssembly (`http-wasm`):** Runs compiled `.wasm` middleware binaries written in Rust, Go, or C++ inside a strict sandbox.

---

## ⚙️ Static vs Dynamic Configuration

![Traefik Static vs Dynamic Configuration Workflow](../../images/traefik_static_vs_dynamic.jpg)
> **Diagram Explanation:** Traefik separates settings that rarely change (**Static Config** loaded once on startup from `traefik.yml`) from your per-app routing rules (**Dynamic Config** hot-reloaded with zero downtime from Docker labels and `dynamic_conf/*.yml`).

Traefik cleanly separates configuration into two types:

```
+-------------------------------------------------------------+
|  STATIC CONFIGURATION  (traefik.yml / CLI flags)            |
|  * EntryPoints definitions (:80, :443, :port/udp)           |
|  * Providers (docker, swarm, file, kubernetes, kv)          |
|  * Certificate resolvers (ACME Let's Encrypt / Tailscale)   |
|  * Operations (api, ping, global) & Plugins (experimental)  |
|  * Observability (log, accessLog, metrics, tracing)         |
|  Note: Loaded ONCE at startup (requires restart)            |
+-------------------------------------------------------------+

+-------------------------------------------------------------+
|  DYNAMIC CONFIGURATION  (Docker Labels / File Provider)     |
|  * HTTP / TCP / UDP Routers & matching rules                |
|  * Middlewares (Auth, Rate Limits, Headers, Redirects)      |
|  * Services (loadBalancer, weighted, mirroring, failover)   |
|  * ServersTransports & TLS (certificates, stores, options)  |
|  Note: Reloaded AUTOMATICALLY in real-time (no restart)     |
+-------------------------------------------------------------+
```

---

## Traefik vs Traditional Nginx

| Feature | Traefik | Traditional Nginx |
|---------|---------|-------------------|
| **Service Discovery** | Automated via Docker labels | Manual virtual host configuration |
| **SSL / Let's Encrypt** | Built-in automated ACME | External tools required (Certbot/cron) |
| **Dynamic Configuration** | Instant zero-downtime reloads | Reload/Restart signal needed |
| **Dashboard & Web UI** | Built-in real-time UI & REST API | Requires 3rd-party software |
| **Microservices Ready** | Native Docker, K8s, Nomad | Complex manual upstream management |

---

## 🏷️ Complete Guide to Traefik Docker Labels & Rules

Before jumping into Chapter 01, here is a **complete decoder** for every Traefik label and routing rule you will use throughout this course.

### 1. Anatomy of a Traefik Label
Every Docker label follows this 6-part dot-separated structure:

```
traefik . http . routers . my-app . rule = Host(`app.example.com`)
   │        │       │         │       │              │
 Prefix  Protocol Section   Name   Property        Value
```

- **`traefik`**: Always starts with `traefik.` so Traefik knows the label belongs to it.
- **Protocol (`http` / `tcp` / `udp`)**: Use `http` for websites/APIs (HTTPS uses `http` too!), `tcp` for raw streams/databases, and `udp` for UDP traffic.
- **Section (`routers` / `middlewares` / `services`)**: Which building block you are configuring.
- **Name (`my-app`)**: Any unique name you choose! *(Tip: Never reuse the same router/service name across two running containers, or they will collide.)*
- **Property & Value**: The setting and its value.

> ⚠️ **Golden Syntax Rule:** Inside `.rule=...`, always wrap domain/path strings in **backticks** (`` ` ``) — **never** single quotes (`'`).

---

### 2. Core & Network Labels

| Label | What It Does |
|---|---|
| `traefik.enable=true` | Turns Traefik routing **ON** for this container (required because we set `exposedByDefault: false` for safety). |
| `traefik.docker.network=traefik_net` | Tells Traefik which Docker network to use if the container is attached to multiple networks (prevents `504 Gateway Timeout`). |

---

### 3. Router Labels (`traefik.http.routers.<name>.*`)

| Label | Example | Explanation |
|---|---|---|
| `.entrypoints` | `web` or `websecure` | Which EntryPoint port (`:80` HTTP or `:443` HTTPS) accepts traffic for this router. |
| `.rule` | ``Host(`app.example.com`)`` | Condition that decides whether an incoming request matches this container. |
| `.priority` | `100` | Tie-breaker when two rules overlap (higher number wins; default is rule length). |
| `.middlewares` | `auth-mw,sec-headers@file` | Comma-separated middlewares applied **left-to-right** before the backend. Add `@file` if defined in `dynamic_conf/`. |
| `.service` | `api@internal` | Explicitly binds the router to a specific service (needed for internal services like the Dashboard or custom service names). |

#### All Traefik v3 Router Rule Matchers

| Matcher | Example | Matches |
|---|---|---|
| **`Host`** | ``Host(`app.example.com`)`` | Exact domain (also supports wildcards like ``Host(`*.example.com`)``). |
| **`HostRegexp`** | ``HostRegexp(`^[a-z]+\.example\.com$`)`` | Domains matching a Go regular expression (Traefik v3 syntax). |
| **`Path`** | ``Path(`/login`)`` | Exact URL path `/login` only. |
| **`PathPrefix`** | ``PathPrefix(`/api`)`` | `/api` and everything under it (`/api/v1/users`). |
| **`Method`** | ``Method(`GET`, `POST`)`` | Specific HTTP methods. |
| **`Header`** | ``Header(`X-API-Key`, `123`)`` | Request with exact header key and value (`HeaderRegexp` for regex). |
| **`Query`** | ``Query(`version`, `2`)`` | URL query string `?version=2` (`QueryRegexp` for regex). |
| **`ClientIP`** | ``ClientIP(`192.168.1.0/24`)`` | Requests coming from a specific IP or CIDR subnet. |
| **`HostSNI`** | ``HostSNI(`db.example.com`)`` / ``HostSNI(`*`)`` | TLS SNI hostname for **TCP** routers (`traefik.tcp.routers.*`). |
| **Operators** | `&&` (AND), `\|\|` (OR), `!` (NOT) | Combine rules, e.g. ``Host(`app.com`) && PathPrefix(`/api`)`` or ``Host(`a.com`) \|\| Host(`b.com`)``. |

---

### 4. TLS / SSL Labels (`traefik.http.routers.<name>.tls.*`)

| Label | Example | Explanation |
|---|---|---|
| `.tls` | `true` | Enables HTTPS termination on this router (automatically enabled when `certresolver` is set). |
| `.tls.certresolver` | `lets-encr` | Tells Traefik which ACME resolver (from `traefik.yml`) should automatically obtain and renew the SSL certificate. |
| `.tls.domains[0].main` | `example.com` | Primary domain for a requested certificate (used with DNS-01 wildcards). |
| `.tls.domains[0].sans` | `*.example.com` | Subject Alternative Names (e.g., wildcard covering all subdomains). |
| `.tls.options` | `require-client-cert@file` | Applies a custom TLS profile (TLS 1.3 ciphers or mTLS client verification). |

---

### 5. Service Labels (`traefik.http.services.<name>.*`)

| Label | Example | Explanation |
|---|---|---|
| `.loadbalancer.server.port` | `9000` | **Container's internal port** (mandatory if the container listens on a port other than `80`, or exposes multiple ports). |
| `.loadbalancer.server.scheme` | `https` | Tells Traefik the backend container itself speaks HTTPS internally (default is `http`). |
| `.loadbalancer.sticky.cookie` | `true` | Enables sticky sessions so one user stays on the same backend container replica. |
| `.loadbalancer.healthcheck.path` | `/health` | Endpoint Traefik polls periodically (with `.interval=10s`) to skip unhealthy backends. |

---

### 6. Common Middleware Labels (`traefik.http.middlewares.<name>.*`)

| Middleware Type | Example Label | What It Does |
|---|---|---|
| **BasicAuth** | `.basicauth.usersfile=/users_credentials` | Prompts for username/password before forwarding (Chapter 04). |
| **RedirectScheme** | `.redirectscheme.scheme=https` | Redirects HTTP requests to HTTPS (`301`/`302`) (Chapter 06). |
| **RateLimit** | `.ratelimit.average=100` (plus `.burst=50`) | Blocks excessive traffic spikes with `429 Too Many Requests` (Chapter 09). |
| **Headers** | `.headers.stsSeconds=31536000` | Injects HSTS, `X-Content-Type-Options`, and custom security headers (Chapter 09). |
| **StripPrefix** | `.stripprefix.prefixes=/api` | Strips `/api` from the path before forwarding to the backend app (Chapter 04). |
| **IPAllowList** | `.ipallowlist.sourcerange=192.168.1.0/24` | Restricts access to trusted LAN/VPN IPs only (Chapter 09). |
| **ForwardAuth** | `.forwardauth.address=http://authelia:9091/api/authz/forward-auth` | Delegates login/2FA checks to an SSO portal like Authelia (Chapter 14). |
| **Compress** | `.compress.encodings=zstd,br,gzip` | Compresses responses automatically with Zstd, Brotli, or Gzip (Chapter 17). |

> 💡 **Putting It All Together (Typical Production Container):**
> ```yaml
> labels:
>   - "traefik.enable=true"
>   - "traefik.docker.network=traefik_net"
>   - "traefik.http.routers.myapp.entrypoints=websecure"
>   - "traefik.http.routers.myapp.rule=Host(`myapp.example.com`)"
>   - "traefik.http.routers.myapp.tls.certresolver=lets-encr"
>   - "traefik.http.routers.myapp.middlewares=sec-headers@file"
>   - "traefik.http.services.myapp.loadbalancer.server.port=8080"
> ```

---

## 🛠️ How to Use Traefik (The 3-File Workflow)

Every Docker project in this course uses the same 3-part layout:

| File | Role | Edit When? |
|---|---|---|
| `traefik.yml` | **Static Config** — Ports (`:80`, `:443`), Docker/File providers, ACME SSL | Rarely (requires Traefik restart) |
| `traefik-docker-compose.yml` | **Traefik Container** — Publishes ports `80`/`443`, mounts `docker.sock:ro` & `traefik.yml`, joins `traefik_net` | Once at setup |
| `<app>-docker-compose.yml` | **Your App Container** — Joins `traefik_net` and adds `traefik.*` labels | Every time you add/update an app (auto-reloaded!) |

### Inside the Traefik Container: Standard Folders & Volume Mappings
Every Traefik container reads its configs, certificates, plugins, and sockets from well-known paths inside the container. Here is what each mapped folder/file does:

| Host Path (Your Folder) | Container Path | Purpose | Read/Write |
|---|---|---|---|
| `./traefik.yml` | `/traefik.yml` *(or `/etc/traefik/traefik.yml`)* | **Static config** loaded once on Traefik boot (`entryPoints`, `providers`, `api`, `log`) | `:ro` (Read-Only) |
| `./dynamic_conf/` | `/dynamic_conf/` *(or `/etc/traefik/rules/` / `/etc/traefik/conf.d/`)* | **Dynamic rules directory** watched by `providers.file.directory` for LAN IPs, shared middlewares & TLS | `:ro` (Read-Only) |
| `/var/run/docker.sock` | `/var/run/docker.sock` | **Docker socket** used by `providers.docker` to auto-discover running containers & labels | `:ro` (Read-Only) |
| `./acme.json` | `/acme.json` *(or `/letsencrypt/acme.json`)* | **ACME certificate vault** storing Let's Encrypt certs (`chmod 600` required on host!) | Read/Write |
| `./certs/` | `/certs/` *(or `/etc/traefik/certs/`)* | **Custom SSL / mTLS / Internal CA files** (`.crt`, `.key`) loaded via `tls.certificates` | `:ro` (Read-Only) |
| `./plugins-local/` | `/plugins-local/` | **Offline local plugins** (`experimental.localPlugins`) structured as `src/<moduleName>/` | `:ro` (Read-Only) |
| `plugins_vol` *(named vol)* | `/plugins-storage/` | **Plugin cache** so downloaded Catalog plugins don't re-download on container restart | Read/Write |
| `./users_credentials` | `/users_credentials` *(or `/etc/traefik/users`)* | **`htpasswd` password file** referenced by `BasicAuth` middleware (`usersFile`) | `:ro` (Read-Only) |
| `./logs/` *(optional)* | `/var/log/traefik/` | **File logs & JSON access logs** *(optional — default logs go to `stdout` for `docker logs traefik`)* | Read/Write |

> 📁 **Tip on `/etc/traefik/rules` vs `/dynamic_conf`:**
> Traefik does **not** force one hardcoded dynamic directory name — whatever path you set in `providers.file.directory:` inside `traefik.yml` is the path Traefik watches! In this course we mount `./dynamic_conf:/dynamic_conf:ro` (or `/etc/traefik/rules` / `/etc/traefik/conf.d` in production stacks). Just make sure the **container path in `docker-compose.yml`** matches **`providers.file.directory` in `traefik.yml`**!

```yaml
# Example volume mapping inside traefik-docker-compose.yml:
volumes:
  - "/var/run/docker.sock:/var/run/docker.sock:ro"
  - "./traefik.yml:/etc/traefik/traefik.yml:ro"
  - "./rules:/etc/traefik/rules:ro"           # Must match providers.file.directory: "/etc/traefik/rules"
  - "./certs:/etc/traefik/certs:ro"
  - "./acme.json:/letsencrypt/acme.json"        # Must match certificatesResolvers.*.acme.storage
  - "./plugins-local:/plugins-local:ro"
  - "traefik_plugins_storage:/plugins-storage"
```

### Testing Domains Locally (Without Buying a Domain)
You can run Chapters **01–04, 06, 09–13, 15–20** on your laptop without owning a real domain:
1. **With `curl` (fastest):** `curl -H "Host: whoami.example.com" http://127.0.0.1`
2. **In a Browser:** Either map `127.0.0.1 whoami.example.com` in `/etc/hosts` (Linux/macOS) or `C:\Windows\System32\drivers\etc\hosts` (Windows), **or** set `MY_DOMAIN=localhost` in `.env` (`*.localhost` resolves to `127.0.0.1` automatically in modern browsers!).

### First-Aid Status Code Decoder (If Something Fails)

| Status Code | What It Means | Quick Fix |
|---|---|---|
| **`404 Not Found`** | Traefik is running, but **no Router matched** | Check `traefik.enable=true`, ``Host(`...`)`` spelling, and `entrypoints=web` |
| **`502 Bad Gateway`** | Router matched, but **Traefik can't reach the app** | Check `loadbalancer.server.port` or `docker logs <app>` |
| **`504 Gateway Timeout`** | Traefik & app are on **different Docker networks** | Ensure both use `traefik_net` (or set `traefik.docker.network=traefik_net`) |
| **`401` / `403` / `429`** | A **Middleware** blocked the request | BasicAuth (`401`), IPAllowList/CrowdSec (`403`), RateLimit (`429`) |

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **None for reading:** This chapter is conceptual—no containers are started here.
- **Before starting Chapter 01:** Have **Docker & Docker Compose v2**, `curl`, and free host ports **`80`** and **`8080`**, or run `./scripts/prepare-labs.sh` (`scripts\prepare-labs.ps1` on Windows) once from the repo root.

This chapter is purely theoretical to explain the architecture. However, to see Traefik in action, you can peek ahead to Chapter 01!

**What to do next:**
Move on to `01-docker-routing` where we will spin up our very first Traefik proxy and route traffic to a dummy application.

---

## 📚 Official Traefik Documentation

- [Traefik Proxy Documentation Portal](https://doc.traefik.io/traefik/)
- [Providers Overview (Docker, File, K8s, KV)](https://doc.traefik.io/traefik/providers/overview/)
- [Routing Overview (EntryPoints, Routers, Services)](https://doc.traefik.io/traefik/routing/overview/)
- [HTTP Middlewares Overview](https://doc.traefik.io/traefik/middlewares/overview/)
- [Observability & Plugins Overview](https://doc.traefik.io/traefik/plugins/)

---


[🏠 Master Index](../../README.md) | [📖 Beginner's Glossary](../../GLOSSARY.md) | [➡️ Next: Chapter 01 — Docker Routing](../01-docker-routing/README.md)