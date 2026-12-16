# 📖 Beginner's Networking, SSL & Traefik Glossary

New to reverse proxies, Docker networking, or HTTPS certificates? Keep this quick decoder handy as you work through Chapters **00–23**.

---

## 🗺️ Visual Quick Reference

```mermaid
flowchart LR
    Client["Client Browser\n127.0.0.1 / Public IP"] -->|"Host Port :80 / :443\n(ports: 80:80)"| Traefik["Traefik Proxy\nTLS Termination or SNI"]
    Traefik -->|"Docker Bridge\ntraefik_net (172.18.0.x)"| App["App Container\nInternal Port :9000\n(server.port=9000)"]
    Traefik -->|"Local LAN\n(192.168.1.x)"| LAN["NAS / Raspberry Pi\nFile Provider (@file)"]
```

> **Key Takeaway:** Only Traefik exposes Host Ports (`80:80`, `443:443`). Backend containers stay private inside `traefik_net` and only declare their internal container port (`loadbalancer.server.port`).

---

## 1. Proxy & Traffic Concepts

| Term | Plain-English Meaning |
|---|---|
| **Reverse Proxy** | Sits in front of your servers (Traefik). Clients talk only to Traefik, and Traefik forwards requests to the right backend container or LAN IP. |
| **Forward Proxy** | Sits in front of *clients* (like a corporate web filter or outbound VPN) to control or hide outbound internet requests. |
| **Load Balancer** | Spreads incoming traffic across multiple identical backend containers (e.g., 3 replicas of an app) using Round-Robin or Weighted splits. |
| **WebSocket (`ws://`/`wss://`)** | A persistent two-way connection (used by chat apps, live dashboards, Portainer, Home Assistant). Traefik supports it automatically. |

---

## 2. Ports & IP Addresses (Biggest Beginner Confusion!)

| Term | What It Means in This Course |
|---|---|
| **Host Port (`ports: "80:80"`)** | Opens a port on your **physical server/laptop**. Only Traefik needs `"80:80"` and `"443:443"` published on the host! |
| **Container Port (`server.port=9000`)** | The internal port an app listens on **inside** Docker (e.g., Portainer listens on `9000`, `whoami` on `80`). Traefik reaches it privately over `traefik_net` without exposing it to the host. |
| **`127.0.0.1` / `localhost`** | Loopback address—always refers to **your own machine**. Modern browsers automatically resolve `*.localhost` to `127.0.0.1`. |
| **Docker Bridge IP (`172.18.0.x`)** | Private internal IP assigned by Docker on `traefik_net`. You will see these inside the Traefik Dashboard under **HTTP → Services**. |
| **LAN IP (`192.168.1.x` / `10.x`)** | Private IP of another device on your home/office network (NAS, Raspberry Pi, VM)—covered in Chapter 03. |
| **Public IP (`203.0.113.x`)** | Your server's internet-facing IP where DNS `A` records point (needed for Let's Encrypt HTTP-01 in Chapter 05). |

---

## 3. SSL / TLS & Certificate Terms

| Term | Plain-English Meaning |
|---|---|
| **TLS / HTTPS** | Encrypts traffic between the browser and Traefik so passwords and cookies cannot be sniffed on the network. |
| **TLS Termination** | Traefik decrypts HTTPS from the client using an SSL certificate, then forwards plain HTTP to the backend container over the private Docker network (most common). |
| **TLS Passthrough** | Traefik reads only the domain name (**SNI**) and forwards the **still-encrypted** TCP stream directly to the backend (Chapter 12). |
| **ACME** | The automated protocol Traefik uses to request and renew free SSL certificates from Let's Encrypt. |
| **HTTP-01 Challenge** | Proves domain ownership by serving a temporary token on public **Port 80** (`/.well-known/acme-challenge/...`). Cannot issue wildcard certs (Chapter 05). |
| **DNS-01 Challenge** | Proves domain ownership by creating a temporary `TXT` record via your DNS provider API (Cloudflare). Works behind firewalls and supports wildcards (Chapter 07). |
| **SAN (Subject Alternative Name)** | Extra domain names covered by one certificate (e.g., `example.com` + `*.example.com`). |
| **Wildcard Certificate (`*.example.com`)** | One certificate that secures every first-level subdomain (`app.example.com`, `api.example.com`) automatically. |
| **SNI (Server Name Indication)** | Allows TLS/TCP routers (`HostSNI(...)`) to read the requested hostname during the TLS handshake before decryption. |
| **mTLS (Mutual TLS)** | Both the server **and** the client must present valid cryptographic certificates to connect (Chapter 15). |

---

## 4. Traefik Building Blocks

| Term | Where Configured | Role |
|---|---|---|
| **Static Config** | `traefik.yml` | Startup settings: EntryPoints, Providers, Certificate Resolvers, Dashboard API, Logging. Requires container restart when edited. |
| **Dynamic Config** | Docker Labels / `dynamic_conf/*.yml` | Live routing rules: Routers, Middlewares, Services, TLS stores. Hot-reloaded automatically with **zero downtime**. |
| **EntryPoint** | Static (`traefik.yml`) | Network port Traefik listens on (`web :80`, `websecure :443`, `traefik :8080`). |
| **Provider** | Static (`traefik.yml`) | Discovery plugin (`docker`, `file`, `kubernetesCRD`, `kubernetesGateway`) that feeds dynamic rules into Traefik. |
| **Router** | Dynamic (`@docker`, `@file`) | Matches incoming requests using `.rule` (`Host`, `PathPrefix`, etc.) and forwards them to a Service. |
| **Middleware** | Dynamic (`@docker`, `@file`) | Modifies requests/responses between Router and Service (`basicauth`, `stripprefix`, `ratelimit`, `headers`, `redirectscheme`). |
| **Service** | Dynamic (`@docker`, `@file`) | Defines target backend servers, ports, load balancing, and health checks. |

---

[🏠 Back to Master Index](./README.md) | [💡 Chapter 00 — What is Traefik & How to Use It](./examples/00-what-is-traefik/README.md) | [🏋️ Practice Challenges](./CHALLENGES.md)
