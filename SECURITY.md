# Security Policy

## Supported Versions

This curriculum and its example Docker/Kubernetes configurations actively track **Traefik Proxy `v3.8.x`** (`traefik:v3.8.2` on the `main` branch).

| Branch / Target | Security & Bug Fixes |
|---|---|
| `main` (`traefik:v3.8.2`) | ✅ Supported |
| Older Traefik v2/v3 tags | ❌ Not supported (upgrade to `v3.8.2`) |

---

## Important Lab vs. Production Security Notice (For Students)

To keep early beginner labs simple to test locally on `127.0.0.1`, several learning chapters intentionally enable convenience settings that **must NOT be exposed to the public internet**:

- **Dashboard `:8080` (`api.insecure: true`):** Enabled in beginner/demo chapters so students can inspect routers and services locally without DNS or certificates. For any internet-facing server, follow **[Chapter 08 — Production-Ready Stack & Secure Dashboard](./chapters/08-production-ready-stack/README.md)** (`api.insecure: false` behind HTTPS + authentication).
- **Direct Docker Socket Mount (`/var/run/docker.sock:ro`):** Used in starter chapters for simplicity. For production hardening, switch to **`docker-socket-proxy`** as shown in **[Chapter 20 — Resilience & Zero-Trust Hardening](./chapters/20-resilience-failover-spiffe-and-security/README.md)**.
- **Demo Credentials & Secrets:** Default `.env.example` passwords (`admin` / `password`), sample htpasswd hashes, and placeholder tokens are strictly for local testing. Never commit real `.env` files, Cloudflare tokens, private keys, or `acme.json` files to Git (`.gitignore` excludes `.env`, `.env.*`, and `chapters/15-custom-ssl-and-mtls/certs/`).

---

## Reporting a Vulnerability

If you discover a security vulnerability in any script, workflow, or configuration template in this repository:

1. **Please do NOT open a public GitHub issue** if the issue could expose users who deploy the template.
2. Report it privately using GitHub's **Private Vulnerability Reporting** (**Security → Advisories → Report a vulnerability** on `https://github.com/meibraransari/traefik-zero-to-hero`).
3. Include the affected chapter/file path, reproduction steps, and your suggested mitigation if available.

*(If you find a security vulnerability in Traefik Proxy itself rather than this tutorial repo, please report it directly to the upstream Traefik security team via `traefik/traefik`.)*
