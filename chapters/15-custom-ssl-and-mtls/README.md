# 🛡️ Chapter 15 — Custom SSL Certificates & Mutual TLS (mTLS)

In enterprise, intranet, or air-gapped environments without public internet access, Let's Encrypt cannot validate domains. In this chapter, we configure **Custom Commercial / Internal Wildcard Certificates** and **Mutual TLS (mTLS)** client certificate authentication.


---

## 👶 Beginner's Explanation (ELI5)
> *Instead of asking Let's Encrypt for public ID badges, you print your own **highly classified government badges (Client Certificates)**. If a visitor doesn't physically possess one of your custom badges, the receptionist won't even talk to them!*

## 💡 Why do we need this?
> For maximum security in corporate intranets, or when dealing with highly sensitive admin panels where even a password prompt is too risky to expose.

---

## 🖼️ Architecture Diagram

![Mutual TLS Handshake Architecture](../../images/traefik_mtls.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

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

### 2. Enforcing mTLS on Specific Application Routers
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.admin-vault.entrypoints=websecure"
  - "traefik.http.routers.admin-vault.rule=Host(`vault.$MY_DOMAIN`)"
  - "traefik.http.routers.admin-vault.tls.options=require-client-cert@file"
```

> 💡 **Server TLS vs. Client mTLS:**
> - `tls.certificates` (`server.crt` + `server.key`) proves **Traefik's identity** to the browser (with SANs like `DNS:*.example.com`).
> - `tls.options` (`clientAuth.caFiles: [/certs/client-ca.crt]`) proves **the client's identity** to Traefik. With `RequireAndVerifyClientCert`, Traefik drops any client that lacks a cert signed by `client-ca.crt` *before* any HTTP request is even processed!

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain or public IP needed).**
- **Docker & Docker Compose v2**, **`curl`**, and **`openssl`** installed on your host (required by `./generate-certs.sh`).
- Host ports **`80`**, **`443`**, and **`8080`** free.

**1. Prepare, Generate Certificates & Start the Stack**
```bash
cp -a .env.example .env
chmod +x generate-certs.sh
./generate-certs.sh
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
docker compose -f mtls-docker-compose.yml up -d
```

**2. Test the mTLS Rejection & Verified Client Access**
Try visiting `https://mtls.example.com` without a client certificate:
```bash
curl -vk --resolve "mtls.example.com:443:127.0.0.1" https://mtls.example.com:443
```
**Output Expectation:** TLS handshake fails because no client certificate was presented!

Now present the generated client certificate:
```bash
curl -v --cacert certs/client-ca.crt \
  --cert certs/client.crt --key certs/client.key \
  --resolve "mtls.example.com:443:127.0.0.1" \
  https://mtls.example.com:443
```
**Output Expectation:** `200 OK` from `whoami`!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **HTTP → Routers**, click **`secure-app@docker`** and confirm `TLS Options` shows **`require-client-cert@file`**.
- Open the **Certificates** tab to see your self-signed `*.example.com` certificate (`server.crt`) loaded into the `default` TLS store from `dynamic-tls-certificates.yml`!

**4. Teardown**
```bash
docker compose -f mtls-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Static config with certificates directory
- 📄 [`dynamic-tls-certificates.yml`](./dynamic-tls-certificates.yml) — TLS store & mTLS definitions
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Compose with certs volume mount
- 🐳 [`mtls-docker-compose.yml`](./mtls-docker-compose.yml) — Protected app enforcing `require-client-cert@file`
- 📜 [`generate-certs.sh`](./generate-certs.sh) — OpenSSL script generating CA, Server & Client certs
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [TLS Certificates, Stores & Mutual TLS (mTLS)](https://doc.traefik.io/traefik/https/tls/)
- [Services & ServersTransport Options](https://doc.traefik.io/traefik/routing/services/)

---

[⬅️ Chapter 14 — SSO & ForwardAuth](../14-sso-forwardauth-authelia/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 16 — Plugins & Security](../16-plugins-and-crowdsec/README.md)
