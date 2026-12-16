# 🔑 Chapter 04 — Middlewares (BasicAuth)

Middlewares are pieces of logic that modify a request before it hits your service. The most common middleware is **BasicAuth**, which places a username/password prompt in front of an application.


---

## 👶 Beginner's Explanation (ELI5)
> *A middleware is like a **bouncer** standing at the door of a club. The receptionist (Router) gives you directions to the club, but the bouncer checks your ID (username/password) before letting you inside.*

## 💡 Why do we need this?
> Some apps (like internal dashboards or databases) do not have their own login screens! BasicAuth protects them from the public internet.

---

---

## 🖼️ BasicAuth Architecture

![BasicAuth Middleware](../../images/traefik_middleware_basicauth.jpg)
> **Diagram Explanation:** Shows the exact moment the middleware intercepts the traffic. Before the service receives the request, the Traefik middleware challenges the user for credentials against a `.htpasswd` file, effectively blocking unauthorized access at the perimeter.

---

## 🏗️ Middleware Execution Flow

```
[ Browser ] ────▶ ┌───────────────┐
                  │ Traefik Proxy │
                  └───────┬───────┘
                          │ (Route matches)
                          ▼
                  ┌───────────────┐
                  │  BasicAuth    │ ◀── (Rejects invalid password with 401 Unauthorized)
                  │  Middleware   │
                  └───────┬───────┘
                          │ (If authenticated)
                          ▼
                  ┌───────────────┐
                  │  Backend App  │
                  └───────────────┘
```

---


## ⚙️ Configuration Setup

### Step 1 — Generate a Password Hash (Optional — Demo Hash Included)
Traefik requires hashed passwords (`htpasswd`). The repo already includes a ready-to-use `users_credentials` file with **Username:** `admin` and **Password:** `password`. To create your own password hash:
```bash
# Using Apache htpasswd (Ubuntu/Debian)
sudo apt install apache2-utils -y
htpasswd -Bbn admin 'MySecretPassword123' > users_credentials

# Or using Docker without installing anything locally:
docker run --rm httpd:alpine htpasswd -nbB admin 'MySecretPassword123' > users_credentials
```

### Step 2 — Define the Middleware
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.whoami.entrypoints=web"
  - "traefik.http.routers.whoami.rule=Host(`whoami.$MY_DOMAIN`)"
    # 1. Define the middleware
  - "traefik.http.routers.whoami.middlewares=auth-middleware"
    # 2. Apply it to the router
  - "traefik.http.middlewares.auth-middleware.basicauth.usersfile=/users_credentials"
```

---

## 🚀 Demo Time: Step-by-Step Practical

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
# users_credentials already mounted in traefik-docker-compose.yml
docker compose -f whoami-docker-compose.yml up -d
```

**2. Test the Authentication**
Using `curl` (no DNS or `/etc/hosts` needed!):
- Default demo credentials in `users_credentials`: **Username:** `admin`, **Password:** `password`.

```bash
# 1. Without credentials -> expect 401 Unauthorized
curl -i -H "Host: whoami.example.com" http://127.0.0.1

# 2. With credentials -> expect 200 OK + whoami response
curl -i -u admin:password -H "Host: whoami.example.com" http://127.0.0.1
```
*(Or open `http://whoami.example.com` in your browser if `/etc/hosts` maps `whoami.example.com` to `127.0.0.1`.)*

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Go to **HTTP → Middlewares** and confirm **`auth-middleware@docker`** is listed with type `BasicAuth`.
- Go to **HTTP → Routers**, click **`whoami@docker`**, and inspect the visual pipeline diagram showing `auth-middleware` sitting right between the Router and the `whoami` Service!

**4. Teardown**
```bash
docker compose -f whoami-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`users_credentials`](./users_credentials) — File containing hashed passwords
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Basic Traefik setup
- 🐳 [`whoami-docker-compose.yml`](./whoami-docker-compose.yml) — Test app protected by inline labels
- 🐳 [`nginx-docker-compose.yml`](./nginx-docker-compose.yml) — Test app protected by `users_credentials` file
- 🔒 [`.env.example`](./.env.example)

---

[⬅️ Chapter 03 — Local IP Routing](../03-local-ip-routing/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 05 — Let's Encrypt HTTP](../05-letsencrypt-http-challenge/README.md)