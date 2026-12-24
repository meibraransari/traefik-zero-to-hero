# 🚀 Traefik — Zero to Hero Guide

<div align="center">

**A complete, offline-first, example-driven learning curriculum to master Traefik v3 (updated for v3.8.2)**

[![GitHub Repository](https://img.shields.io/badge/GitHub-traefik--zero--to--hero-blue?style=for-the-badge&logo=github)](https://github.com/meibraransari/traefik-zero-to-hero)

</div>

![Traefik Architecture](./images/traefik_architecture_overview.jpg)

---

## 📋 Course Curriculum & Chapter Index

Follow the curriculum in order—from **Concepts & Easy Local Labs** → **SSL & Production** → **Security & Observability** → **Advanced Traffic Engineering** → **Kubernetes**. Every lab chapter has the **Traefik Dashboard** enabled so you can visually verify how Traefik routes every deployment!

### 🟢 Stage 1: Foundation & Core Concepts (Explanation → Easy)

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **00** | 💡 **What is Traefik & How to Use It** | Architecture, **all Traefik v3.8 components** (HTTP/TCP/UDP, Providers, 4 Service types, TLS, ServersTransport, Operations, Observability, Plugins), Static vs Dynamic, **Labels decoder** | [📖 Read Chapter 00](./chapters/00-what-is-traefik/README.md) |
| **01** | 🐳 **Routing to Docker Containers** | Socket auto-discovery, `exposedByDefault: false`, `traefik_net` & container labels | [📖 Read Chapter 01](./chapters/01-docker-routing/README.md) |
| **02** | 📊 **Traefik Dashboard & Live Inspection** | `api@internal` workflow, every UI tab (Routers, Services, Middlewares, Certificates), REST API | [📖 Read Chapter 02](./chapters/02-traefik-dashboard/README.md) |
| **03** | 🖥️ **Routing to Local IP Addresses** | Hot-reloading File Provider (`dynamic_conf`), `loadBalancer` for LAN/NAS/VMs & host apps | [📖 Read Chapter 03](./chapters/03-local-ip-routing/README.md) |
| **04** | 🔑 **Middlewares: BasicAuth, StripPrefix & WebSockets** | Password hashing (`htpasswd`), `PathPrefix` + `StripPrefix` API gateway & WebSockets | [📖 Read Chapter 04](./chapters/04-middlewares-basicauth/README.md) |

### 🔵 Stage 2: SSL/TLS & Production Essentials (Easy → Intermediate)

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **05** | 🔒 **Let's Encrypt — HTTP Challenge** | Automated SSL via ACME HTTP-01 on port 80, switching to `websecure` | [📖 Read Chapter 05](./chapters/05-letsencrypt-http-challenge/README.md) |
| **06** | 🔀 **Redirect HTTP to HTTPS** | Global port 80 to 443 redirection via `entryPoints.web.http.redirections` | [📖 Read Chapter 06](./chapters/06-http-to-https-redirect/README.md) |
| **07** | 🌐 **Let's Encrypt — DNS Challenge** | Wildcard SSL (`*.domain.com`) via Cloudflare API without exposing port 80 | [📖 Read Chapter 07](./chapters/07-letsencrypt-dns-challenge-cloudflare/README.md) |
| **08** | 🏰 **Production-Ready Stack & Secure Dashboard** | Securing `api@internal` with HTTPS + BasicAuth (`insecure: false`), unified apps stack | [📖 Read Chapter 08](./chapters/08-production-ready-stack/README.md) |

### 🟡 Stage 3: Hardening, Diagnostics & Reference (Intermediate)

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **09** | ⚙️ **Advanced Configuration & Security** | TLS 1.2/1.3 ciphers, HSTS/XSS security headers, rate limiting, active health checks | [📖 Read Chapter 09](./chapters/09-advanced-configuration/README.md) |
| **10** | 🩺 **Troubleshooting & Diagnostics** | Debug logging, Dashboard error inspection, `acme.json` inspector, route testing tools | [📖 Read Chapter 10](./chapters/10-troubleshooting-and-diagnostics/README.md) |
| **11** | ⚡ **Quick Reference & Master Cheat Sheet** | Traefik v3 label cheat sheet, rule syntax, production templates, middleware library | [📖 Read Chapter 11](./chapters/11-quick-reference-and-cheat-sheet/README.md) |

### 🟠 Stage 4: Non-HTTP, Observability & Enterprise Security (Intermediate → Hard)

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **12** | 🔌 **TCP & UDP Routing (Non-HTTP)** | Routing databases (Postgres/Redis), game servers, SNI & TLS passthrough | [📖 Read Chapter 12](./chapters/12-tcp-udp-routing/README.md) |
| **13** | 📈 **Observability: Metrics, Tracing & Logs** | Native Prometheus metrics, OpenTelemetry/Jaeger tracing, Grafana & JSON access logs | [📖 Read Chapter 13](./chapters/13-observability-metrics-tracing/README.md) |
| **14** | 🔐 **SSO & ForwardAuth (Authelia)** | Centralized 2FA/MFA Single Sign-On portal protecting all subdomains (`/api/authz/forward-auth`) | [📖 Read Chapter 14](./chapters/14-sso-forwardauth-authelia/README.md) |
| **15** | 🛡️ **Custom SSL & Mutual TLS (mTLS)** | Internal CA / commercial certificates, client certificate verification | [📖 Read Chapter 15](./chapters/15-custom-ssl-and-mtls/README.md) |
| **16** | 🛑 **Plugins & WAF Security (CrowdSec)** | Traefik plugin ecosystem, CrowdSec bouncer (`v1.8.4`) & real-time IP banning | [📖 Read Chapter 16](./chapters/16-plugins-and-crowdsec/README.md) |

### 🔴 Stage 5: Modern Protocols, Traffic Engineering & Zero-Trust (Hard)

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **17** | ⚡ **HTTP/3 (QUIC) & Zstd/Brotli** | Traefik v3 native HTTP/3 QUIC over UDP and Zstd/Brotli/Gzip compression | [📖 Read Chapter 17](./chapters/17-http3-quic-and-brotli/README.md) |
| **18** | ⚖️ **Canary & Traffic Mirroring** | Weighted Round Robin (Canary Deployments) and Traffic Shadowing | [📖 Read Chapter 18](./chapters/18-canary-and-mirroring/README.md) |
| **19** | 🧩 **Multi-Layer Routing, Tap & Wasm (v3.8)** | Traefik v3.6–v3.8 `parentRefs`, service middlewares, native `tap` auditing, Wasm & Yaegi v2 | [📖 Read Chapter 19](./chapters/19-v38-multilayer-routing-tap-and-wasm/README.md) |
| **20** | 🛡️ **Resilience & Zero-Trust Hardening** | `failover`, `circuitBreaker`, status `retry`, `docker-socket-proxy` & SPIFFE/SPIRE | [📖 Read Chapter 20](./chapters/20-resilience-failover-spiffe-and-security/README.md) |
| **21** | 🦖 **Tailscale Zero-Trust Integration** | Traefik v3 Tailscale certificates for secure, private VPN mesh routing | [📖 Read Chapter 21](./chapters/21-tailscale-integration/README.md) |

### ☸️ Stage 6: Kubernetes & Cloud-Native (Cluster Scale)

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **22** | ☸️ **Kubernetes (K3s) & CRDs** | Translating Docker labels to Kubernetes `IngressRoute`, `Middleware` (`traefik.io/v1alpha1`) & `Secret` | [📖 Read Chapter 22](./chapters/22-kubernetes-ingressroute/README.md) |
| **23** | 🧭 **K8s Gateway API & NGINX Migration** | Kubernetes Gateway API (`v1.7`) and zero-rewrite `kubernetesIngressNGINX` provider | [📖 Read Chapter 23](./chapters/23-kubernetes-gateway-api-and-nginx-migration/README.md) |

### 🧩 Stage 7: Extra Web Middlewares, CLI & Top GitHub Ecosystem Patterns

| # | Chapter | Topic & Highlights | Chapter Guide & Offline Examples |
|---|---------|-------------------|----------------------------------|
| **24** | 🌐 **CORS, ErrorPages, InFlightReq & CLI Flags** | SPA CORS headers, `redirectRegex`, custom error pages, `inFlightReq`, CLI flags, Swarm & `/plugins-local` | [📖 Read Chapter 24](./chapters/24-cors-errorpages-and-cli-patterns/README.md) |
| **25** | 🌍 **Ecosystem Power-Ups & Top 20 GitHub Patterns** | Trusted Real-IP (`forwardedHeaders`/`proxyProtocol`), `traefik-certs-dumper`, `Tinyauth`/OIDC, `Sablier` scale-to-zero, `traefik-kop`, Edge Plugins & Top 20 GitHub audit | [📖 Read Chapter 25](./chapters/25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md) |
| **26** | 🔌 **Traefik Plugins Deep Dive (Types, Install & Debug)** | Middleware vs Provider plugins, Catalog `plugins` vs offline `localPlugins`, Yaegi v1/v2 & Wasm, `/plugins-storage`, writing & debugging a local Go plugin | [📖 Read Chapter 26](./chapters/26-traefik-plugins-deep-dive/README.md) |

---

## ⚡ Prerequisites & First-Time Lab Setup

### 1. Required for All Local Labs (No Domain Needed!)
Chapters **00–04, 06, 09–13, 15–20, 24–26** run **100% locally** on `127.0.0.1` using `curl -H "Host: ..."` or `/etc/hosts`:
- 🐳 **Docker & Docker Compose** installed and running
- 🔧 **`curl`** (for testing routes from your terminal)

### 2. Required Only for Public SSL / Cloud / Cluster Labs
- 🌍 A registered **domain name** + public **Ports 80 & 443** (Chapters **05, 08, 14**)
- ☁️ A **Cloudflare** account & scoped DNS API Token (Chapters **07, 08**)
- 🦖 A **Tailscale** account (Chapter **21**) or **Kubernetes / K3s** cluster (Chapters **22, 23**)

### 3. One-Time Setup & Golden Lab Rule
```bash
git clone https://github.com/meibraransari/traefik-zero-to-hero.git
cd traefik-zero-to-hero

# Recommended one-command prep (creates traefik_net, copies .env.example -> .env, sets chmod 600 acme.json):
./scripts/prepare-labs.sh        # Linux / macOS
# .\scripts\prepare-labs.ps1     # Windows PowerShell

# Golden Lab Rule — Edit ONLY .env, then sync all YAML configs automatically (no manual YAML editing needed!):
#   Traefik static/dynamic YAML files (traefik.yml, dynamic*.yml) do NOT expand .env variables on their own.
#   Inside any chapter folder, edit .env and run:
# ../../scripts/set-env.sh         # Linux / macOS  (or ./scripts/set-env.sh from repo root for all chapters)
# ..\..\scripts\set-env.ps1      # Windows PowerShell

# Verify any running lab & inspect broken routers in one command:
# ./scripts/verify-lab.sh whoami.example.com
# .\scripts\verify-lab.ps1 -HostHeader whoami.example.com
```

### 4. Option B: Zero-Setup Cloud Lab (Dev Container / Codespaces) & Course Website
Using [`.devcontainer/devcontainer.json`](./.devcontainer/devcontainer.json), the repo automatically installs **Docker-in-Docker**, runs `./scripts/prepare-labs.sh`, and forwards ports **`80`** & **`8080`**:

- **In GitHub Codespaces (Browser — No Local Install Needed):**
  1. Click **`<> Code` → `Codespaces` → `Create codespace on main`**.
  2. Wait ~60 seconds for setup, then open the **Ports** tab and click the forwarded **`8080`** URL (append `/dashboard/` for the Traefik Dashboard UI).
- **Locally in VS Code (Dev Containers):**
  1. Start **Docker Desktop** and install the VS Code **Dev Containers** extension (`ms-vscode-remote.remote-containers`).
  2. Open this folder in VS Code → press **`Ctrl+Shift+P`** (or click bottom-left **`><`**) → choose **`Dev Containers: Reopen in Container`**.

> 📚 **Extra Beginner Resources:**
> - 📖 **[Networking, SSL & Traefik Glossary](./GLOSSARY.md)** — Plain-English decoder for Ports, IP Zones, ACME, SNI, SAN, TLS Termination vs. Passthrough.
> - 🏋️ **[Hands-On Practice Challenges & Final Capstone](./CHALLENGES.md)** — 5 unguided mini-labs + a **Portfolio-Ready Capstone Project** with collapsible solutions!
> - 🌐 **[Behind Hostel Wi-Fi / CGNAT? Tunnel Guide](./CGNAT_TUNNEL_GUIDE.md)** — Expose Traefik publicly via `Cloudflare Tunnel` or `Pangolin` (WireGuard) without opening router ports `80`/`443`.

> ⚠️ **Golden Rule Before Switching Chapters:**
> Every chapter runs its own `traefik` container on ports `80` / `443`. **Always run `docker compose -f <file> down`** at the end of a chapter before starting the next chapter—otherwise Docker will say `port is already allocated` or `container name "/traefik" is already in use`!
>
> *(Stuck with leftover containers? Run our one-command cleanup helper: `./scripts/reset-labs.sh` on Linux/macOS or `.\scripts\reset-labs.ps1` on Windows PowerShell.)*

---

## 🤝 Contributing

Contributions are welcome! Please see the detailed guidelines in [CONTRIBUTING.md](CONTRIBUTING.md).

For a quick summary:
1. Fork the repository
2. Create a feature branch: `git checkout -b feat/my-feature`
3. Commit your changes following [Conventional Commits](https://www.conventionalcommits.org/)
4. Push to the branch and open a Pull Request

---

## 📄 License

MIT License — see [LICENSE.md](LICENSE.md) for details.

---

<div align="center">

Made with ❤️ for the self-hosting community

**[What is Traefik & How to Use It](./chapters/00-what-is-traefik/README.md) · [Traefik Dashboard](./chapters/02-traefik-dashboard/README.md) · [Glossary](./GLOSSARY.md) · [CGNAT Tunnel Guide](./CGNAT_TUNNEL_GUIDE.md) · [Challenges & Capstone](./CHALLENGES.md) · [Cheat Sheet](./chapters/11-quick-reference-and-cheat-sheet/README.md)**

</div>
