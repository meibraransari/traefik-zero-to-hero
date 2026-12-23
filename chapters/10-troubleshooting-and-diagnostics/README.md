# 🩺 Chapter 10 — Troubleshooting & Diagnostics

When Traefik returns a `404 Not Found`, a `502 Bad Gateway`, or fails to fetch SSL certificates, you need the right tools to debug the pipeline.


---

## 👶 Beginner's Explanation (ELI5)
> *When the receptionist gets confused and gives a visitor a "404 Not Found" error, you need the blueprints and **security camera footage (Logs)** to figure out exactly where the miscommunication happened.*

## 💡 Why do we need this?
> Because things will eventually break. Knowing how to read the logs and inspect the certificates is the difference between a 5-minute fix and a 5-hour headache.

---

## 🖼️ Architecture Diagram

![Troubleshooting and Logging Architecture](../../images/traefik_troubleshooting.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ Traefik Debugging Pipeline

```
[ HTTP 404 / 502 ]
        │
┌───────▼─────────────────┐
│ 1. Check Traefik Logs   │ ──▶ `docker logs traefik` (Look for ACME errors)
├─────────────────────────┤
│ 2. Check App Logs       │ ──▶ `docker logs my-app` (Did the app crash?)
├─────────────────────────┤
│ 3. Inspect acme.json    │ ──▶ Is the certificate actually there?
├─────────────────────────┤
│ 4. Check Traefik UI     │ ──▶ `https://traefik.example.com` (Are routers red/green?)
└─────────────────────────┘
```

---

## ⚙️ Configuration Setup

### Step 1 — Enable Debug Logging
Change `traefik.yml`:
```yaml
log:
  level: DEBUG
```

### Step 2 — Use the `acme.json` Inspector Script
We've included a Python script to safely parse your `acme.json` to verify if Let's Encrypt successfully gave you a certificate, without messing up the file formatting.

```bash
python diag-inspect-acme.py ../07-letsencrypt-dns-challenge-cloudflare/acme.json
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2**, **`curl`**, and **`python3`** (used by `diag-inspect-acme.py`).
- Host ports **`80`**, **`443`**, and **`8080`** free, and `chmod 600 acme.json`.

> ⚠️ **If Testing Real Staging ACME in [`traefik-debug.yml`](./traefik-debug.yml):**
> Update `MY_DOMAIN` in `.env` and replace `test@example.com` with your real email if testing staging issuance:
> ```yaml
> certificatesResolvers:
>   lets-encr-staging:
>     acme:
>       email: test@example.com   # <-- Replace with your real email when testing ACME
> ```

**1. Prepare & Start the Debug Stack + Broken Practice Apps**
```bash
cp -a .env.example .env
chmod 600 acme.json
docker network create traefik_net || true
docker compose -f traefik-debug-docker-compose.yml up -d
docker compose -f broken-demo-docker-compose.yml up -d
```

**2. 🔍 Diagnose Bug #1 in Traefik Dashboard (`Red` Router)**
Open **`http://127.0.0.1:8080/dashboard/`**:
- On **Overview**, notice the **Red Error** count on HTTP Routers.
- Go to **HTTP → Routers** and click **`broken-red@docker`**—the UI shows the exact error: `middleware "does-not-exist@docker" does not exist`.

**3. Diagnose Bug #2 Using `diag-test-routing` & JSON Access Logs (`502 Bad Gateway`)**
Run the included routing test script against `badport.example.com`:
```bash
# Linux / macOS:
chmod +x diag-test-routing.sh
./diag-test-routing.sh 127.0.0.1 badport.example.com

# Windows PowerShell:
# .\diag-test-routing.ps1 -ServerIp 127.0.0.1 -Domain badport.example.com
```
You will get `502 Bad Gateway`! Inspect Traefik's filtered 4xx/5xx JSON access log and debug logs:
```bash
docker exec traefik-debug tail -n 10 /var/log/traefik/access.log
docker logs --tail 30 traefik-debug
```
*(Try fixing both bugs in `broken-demo-docker-compose.yml`: remove the `middlewares=does-not-exist` label and change `port=9999` to `port=80`, then re-run `docker compose -f broken-demo-docker-compose.yml up -d` and watch everything turn Green!)*

**4. Inspect `acme.json` Certificates (Optional)**
Run the included python script to safely parse SSL certificates without corrupting the file:
```bash
python3 diag-inspect-acme.py ../07-letsencrypt-dns-challenge-cloudflare/acme.json
```

**5. Teardown**
```bash
docker compose -f broken-demo-docker-compose.yml down
docker compose -f traefik-debug-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik-debug.yml`](./traefik-debug.yml) — Configuration with DEBUG level logging
- 🐳 [`traefik-debug-docker-compose.yml`](./traefik-debug-docker-compose.yml)
- 🐳 [`broken-demo-docker-compose.yml`](./broken-demo-docker-compose.yml) — Practice stack with intentional errors to debug
- 🐍 [`diag-inspect-acme.py`](./diag-inspect-acme.py) — Python script to read ACME certs safely
- 📜 [`diag-test-routing.sh`](./diag-test-routing.sh) — Bash script to test container networking
- 📜 [`diag-test-routing.ps1`](./diag-test-routing.ps1) — PowerShell script equivalent
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Traefik Logs Configuration](https://doc.traefik.io/traefik/observability/logs/)
- [HTTP Access Logs Reference](https://doc.traefik.io/traefik/observability/access-logs/)
- [Dashboard & Internal API Debugging](https://doc.traefik.io/traefik/operations/dashboard/)
- [REST API Endpoints](https://doc.traefik.io/traefik/operations/api/)

---

[⬅️ Chapter 09 — Advanced Config](../09-advanced-configuration/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 11 — Master Cheat Sheet](../11-quick-reference-and-cheat-sheet/README.md)