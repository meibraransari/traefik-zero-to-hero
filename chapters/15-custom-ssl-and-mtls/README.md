# 🛡️ Chapter 15 — Custom SSL Certificates & Mutual TLS (mTLS)

In enterprise, intranet, or air-gapped environments without public internet access, Let's Encrypt cannot validate domains. In this chapter, we configure **Custom Commercial / Internal Wildcard Certificates** and **Mutual TLS (mTLS)** client certificate authentication.

---

## 👶 Beginner's Explanation (ELI5)
> *Instead of asking Let's Encrypt for public ID badges, you print your own **corporate root badge stamp (`client-ca.crt`)** and issue **employee ID badges (`client.crt`)**. Traefik verifies its own server badge (`server.crt`) to your browser, **and** demands that your device show a valid employee badge (`client.crt`) before letting any HTTP request inside!*

## 💡 Why do we need this?
> For internal corporate apps, air-gapped networks, or sensitive admin panels where even showing a login page to strangers without a trusted client certificate is too risky.

---

## 🖼️ Architecture Diagram

![Mutual TLS Handshake Architecture](../../images/traefik_mtls.jpg)
> **Diagram Explanation:** Mutual TLS (2-way TLS) handshake: Traefik presents `server.crt` to prove its domain identity, and simultaneously demands `client.crt` signed by `client-ca.crt` before completing the encrypted session.

---

## 🏗️ Mutual TLS (mTLS) Handshake Flow

```
[ Client Device ]                                            [ Traefik Proxy ]
       │                                                             │
       │ ── 1. ClientHello ────────────────────────────────────────▶ │
       │ ◀─ 2. ServerHello + Server Certificate (server.crt) ─────── │
       │ ◀─ 3. Certificate Request (Requires Client Certificate) ─── │
       │                                                             │
       │ ── 4. Client Certificate (client.crt) ────────────────────▶ │
       │                                                             │  (Validates client.crt
       │                                                             │   against client-ca.crt)
       │                                                             │
       │ ◀─ 5. Handshake Complete (Encrypted Session Established) ─▶ │
```

---

## ⚙️ Configuration Setup

### 1. File Provider Certificate Store (`dynamic-tls-certificates.yml`)
```yaml
tls:
  certificates:
    - certFile: /certs/server.crt
      keyFile: /certs/server.key
      stores:
        - default

  options:
    # mTLS profile: Clients MUST present a valid cert signed by client-ca.crt
    require-client-cert:
      minVersion: VersionTLS13
      clientAuth:
        caFiles:
          - /certs/client-ca.crt
        clientAuthType: RequireAndVerifyClientCert
```

### 2. Understanding the Generated Files (`./certs/`)
When you run [`generate-certs.sh`](./generate-certs.sh), it reads `MY_DOMAIN` from `.env` and creates 4 key artifacts:

| File | Role | Who Uses It? |
|---|---|---|
| `client-ca.crt` | **Internal Root CA** (the master stamp) | Mounted in Traefik (`caFiles`) + passed to `curl --cacert` |
| `server.crt` & `server.key` | **Server HTTPS Certificate** (`*.$MY_DOMAIN`) | Loaded by Traefik `tls.certificates` (`default` store) |
| `client.crt` & `client.key` | **Client Identity Badge** signed by `client-ca.crt` | Presented by `curl --cert ... --key ...` |
| `client.p12` | **PKCS#12 Browser Bundle** (empty password) | Imported into Chrome / Firefox / Edge for browser testing |

### 3. All 5 Traefik `clientAuthType` Modes

| Mode | Client Cert Required? | Verified Against `caFiles`? | Best Use Case |
|---|---|---|---|
| `NoClientCert` | No | No | Normal HTTPS (default) |
| `RequestClientCert` | Optional | No | Ask browser, allow even if skipped |
| `RequireAnyClientCert` | Yes | No | Accept any client cert (app inspects it) |
| `VerifyClientCertIfGiven` | Optional | Yes (if sent) | Mixed public + VIP API clients |
| **`RequireAndVerifyClientCert`** | **Yes** | **Yes (strict)** | **Strict Zero-Trust mTLS (used in this lab)** |

### 4. Enforcing mTLS on a Container Router ([`mtls-docker-compose.yml`](./mtls-docker-compose.yml))
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.docker.network=${DEFAULT_NETWORK:-traefik_net}"
  - "traefik.http.routers.secure-app.rule=Host(`mtls.${MY_DOMAIN:-example.com}`)"
  - "traefik.http.routers.secure-app.entrypoints=websecure"
  - "traefik.http.routers.secure-app.tls=true"
  - "traefik.http.routers.secure-app.tls.options=require-client-cert@file"
```
> 💡 **Important:** Notice we use `tls=true` + `tls.options=require-client-cert@file`—**no** `certresolver` (`lets-encr`), because Traefik serves your custom `/certs/server.crt` from [`dynamic-tls-certificates.yml`](./dynamic-tls-certificates.yml) instead of calling Let's Encrypt!

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (Works with default `example.com` OR any custom `MY_DOMAIN` you set in `.env`).**
- **Docker & Docker Compose v2**, **`curl`**, and **`openssl`** installed on your host *(to run `./generate-certs.sh`)*.
- Host ports **`80`**, **`443`**, and **`8080`** free.
- **Important Order:** Always edit `.env` and run `./generate-certs.sh` **before** starting `traefik-docker-compose.yml` (if you change `MY_DOMAIN` later, re-run `./generate-certs.sh` and restart Traefik).

**1. Prepare `.env`, Generate Matching Certificates & Start the Stack**
```bash
cp -a .env.example .env
# Optional: edit .env and set MY_DOMAIN=yourdomain.com (defaults to example.com)

chmod +x generate-certs.sh
./generate-certs.sh            # Reads MY_DOMAIN from .env automatically!

docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f mtls-docker-compose.yml up -d
```

**2. Test mTLS Rejection (No Client Cert) vs. Verified Access (With Client Cert)**
Load `.env` into your shell so `${MY_DOMAIN}` matches both the router and generated certificate:
```bash
source .env

# TEST A: Without client certificate -> TLS handshake MUST FAIL!
curl -vk --resolve "mtls.${MY_DOMAIN}:443:127.0.0.1" "https://mtls.${MY_DOMAIN}:443"
```
**Output Expectation (Test A):** Fails during the TLS handshake (`alert bad certificate` / `certificate required`) because no client certificate was sent!

Now present the generated client certificate (`client.crt` + `client.key`) and trust our internal Root CA (`client-ca.crt`):
```bash
# TEST B: With client certificate + Root CA -> expects HTTP 200 OK!
curl -v --cacert certs/client-ca.crt \
  --cert certs/client.crt --key certs/client.key \
  --resolve "mtls.${MY_DOMAIN}:443:127.0.0.1" \
  "https://mtls.${MY_DOMAIN}:443"
```
**Output Expectation (Test B):** `200 OK` from `whoami`! *(Optional browser test: import `certs/client.p12` with an empty password into your browser's Personal Certificates store and visit `https://mtls.<MY_DOMAIN>`.)*

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers**, click **`secure-app@docker`** and confirm `TLS Options` shows **`require-client-cert@file`**.
- Open the **Certificates** tab to confirm your custom certificate for **`*.<MY_DOMAIN>`** (`server.crt`) is loaded into the `default` TLS store from [`dynamic-tls-certificates.yml`](./dynamic-tls-certificates.yml).

### Common Beginner Errors in Chapter 15

| Error | Cause | Fix |
|---|---|---|
| `certificate subject name does not match` | Changed `MY_DOMAIN` in `.env` **after** generating certs | Re-run `./generate-certs.sh`, then `docker compose -f traefik-docker-compose.yml restart traefik` |
| `TRAEFIK DEFAULT CERT` shown | `./certs/server.crt` didn't exist when Traefik booted | Run `./generate-certs.sh` and `docker compose -f traefik-docker-compose.yml restart traefik` |
| `tls: certificate required` / `bad certificate` | Expected! Client didn't pass `--cert` & `--key` | Include `--cacert certs/client-ca.crt --cert certs/client.crt --key certs/client.key` |

**4. Teardown**
```bash
docker compose -f mtls-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config enabling Docker & File providers
- 📄 [`dynamic-tls-certificates.yml`](./dynamic-tls-certificates.yml) — Custom `default` TLS store & `require-client-cert` mTLS options
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik v3.8.2 mounting `./certs:/certs:ro`
- 🐳 [`mtls-docker-compose.yml`](./mtls-docker-compose.yml) — Protected `whoami` app reading `MY_DOMAIN` from `.env`
- 📜 [`generate-certs.sh`](./generate-certs.sh) — OpenSSL script generating CA, wildcard server cert (`*.$MY_DOMAIN`), client cert & `.p12` bundle
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [TLS Certificates, Stores & Mutual TLS (mTLS)](https://doc.traefik.io/traefik/https/tls/)
- [Services & ServersTransport Options](https://doc.traefik.io/traefik/routing/services/)

---

[⬅️ Chapter 14 — SSO & ForwardAuth](../14-sso-forwardauth-authelia/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 16 — Plugins & Security](../16-plugins-and-crowdsec/README.md)
