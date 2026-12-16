# 🌐 Behind Hostel Wi-Fi or CGNAT? Expose Traefik Without Opening Ports

Many college students and homelab learners sit behind **Campus Firewalls** or **Carrier-Grade NAT (CGNAT)** where you **cannot open ports `80` and `443`** on your router—meaning [Chapter 05 (HTTP-01 Let's Encrypt)](./examples/05-letsencrypt-http-challenge/README.md) cannot reach your machine from the public internet.

Here are **two free/low-cost ways** to expose your local Traefik proxy publicly over HTTPS **with zero inbound firewall ports opened**.

---

## 👶 Beginner's Explanation (ELI5)
> *Normally visitors ring your front door (`Ports 80/443`), which campus security blocks. Instead, **your laptop dials OUT** to a trusted meeting lobby in the cloud (`Cloudflare` or your own tiny `VPS`). Because outbound traffic is always allowed, visitors walk into that cloud lobby and travel back down your secure tunnel straight into Traefik!*

---

## 🔍 Which Tunnel Should You Choose?

| Method | Best For | Cost | Self-Hosted? | Covered Elsewhere |
|---|---|---|---|---|
| **1. Cloudflare Tunnel (`cloudflared`)** | Free instant public HTTPS domains from hostel Wi-Fi or CGNAT | **$0 / Free** (domain required) | Managed edge | Paired with [Ch 25 Real-IP](./examples/25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md) |
| **2. Pangolin (`fosrl/pangolin`)** | Full 100% open-source WireGuard + Traefik self-hosted tunnel | Cheap VPS (~\$4/mo) | **Yes (100% OSS)** | Built directly on Traefik! |
| **3. Tailscale Mesh VPN** | Private access only for your phone/laptop (`*.ts.net` HTTPS) | **$0 / Free** (personal) | Mesh VPN | [Chapter 21](./examples/21-tailscale-integration/README.md) |

---

## 🚀 Option A — Cloudflare Tunnel (`cloudflared`) in Front of Traefik

Run one lightweight `cloudflared` container on `traefik_net`. Every subdomain (`*.yourdomain.com`) goes over Cloudflare Edge → encrypted Tunnel → `http://traefik:80`:

```yaml
name: cgnat-cloudflare-tunnel

services:
  cloudflared:
    image: "cloudflare/cloudflared:latest"
    container_name: "cloudflared-tunnel"
    restart: unless-stopped
    command: tunnel --no-autoupdate run
    environment:
      # Create a tunnel in Cloudflare Zero Trust Dashboard -> Networks -> Tunnels
      # and route public hostname "*.yourdomain.com" -> Service: HTTP -> "traefik:80"
      TUNNEL_TOKEN: "${CLOUDFLARE_TUNNEL_TOKEN}"

networks:
  default:
    name: traefik_net
    external: true
```

### Important Tip for Real Visitor IPs
Because traffic arrives inside `traefik_net` from `cloudflared`, add `forwardedHeaders.trustedIPs` for `172.16.0.0/12` in `traefik.yml` (just like [Chapter 25](./examples/25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md)) so `rateLimit`, `ipAllowList`, and logs record the real visitor IP (`CF-Connecting-IP` / `X-Forwarded-For`) instead of the `cloudflared` container IP!

---

## 🦖 Option B — Self-Hosted WireGuard Tunnel (`fosrl/pangolin`)

Don't want to depend on Cloudflare's proxy? **`fosrl/pangolin`** is one of the fastest-growing Traefik ecosystem projects on GitHub:
1. You deploy **Pangolin** (which runs **Traefik** + **Gerbil WireGuard gateway** + **Badger auth**) on a tiny public VPS with a public IP.
2. On your home/dorm machine, you run the **`newt`** tunnel agent in Docker—**still zero router port-forwarding needed**.
3. Visitors connect over HTTPS to your VPS → Traefik terminates Let's Encrypt SSL → forwards through WireGuard directly to your local container!

---

[🏠 Back to Master Index](./README.md) | [📖 Beginner's Glossary](./GLOSSARY.md) | [🌍 Chapter 25 — Ecosystem Power-Ups](./examples/25-ecosystem-realip-certs-dumper-oidc-sablier-kop/README.md)
