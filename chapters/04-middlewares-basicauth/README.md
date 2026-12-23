# 🔑 Chapter 04 — Middlewares (BasicAuth, StripPrefix & WebSockets)

Middlewares are pieces of logic that modify a request before it hits your service. In this chapter, you'll master **BasicAuth** (password protection), **PathPrefix + StripPrefix** (hosting multiple microservices under one domain), and **WebSockets** (supported automatically by Traefik!).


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
Traefik requires hashed passwords (`htpasswd`). The repo already includes a ready-to-use `users_credentials` file with **Username:** `admin` and **Password:** `password`. To regenerate or customize the file (change `'password'` for real deployments):
```bash
# Using Apache htpasswd (Ubuntu/Debian)
sudo apt install apache2-utils -y
htpasswd -Bbn admin 'password' > users_credentials

# Or using Docker without installing anything locally:
docker run --rm httpd:alpine htpasswd -nbB admin 'password' > users_credentials
```

### Step 2 — Define BasicAuth Middleware & Execution Order ("Onion Model")
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.whoami.entrypoints=web"
  - "traefik.http.routers.whoami.rule=Host(`whoami.$MY_DOMAIN`)"
    # 1. Attach the middleware to the router (chain multiple with commas: mw1,mw2)
  - "traefik.http.routers.whoami.middlewares=auth-middleware"
    # 2. Define the middleware (reads mounted /users_credentials file)
  - "traefik.http.middlewares.auth-middleware.basicauth.usersfile=/users_credentials"
```
> 💡 **Two Key Middleware Rules:**
> 1. **Execution Order (Onion Model):** When chaining middlewares (`middlewares=mw1,mw2`), requests pass through **`mw1` → `mw2` → App**, and responses return **`App` → `mw2` → `mw1`**.
> 2. **Inline Hash Escaping:** If you ever put a password hash directly in a Compose label (`basicauth.users=`) instead of a `usersfile`, double every `$` sign (`$$apr1$$...`) so Docker Compose doesn't treat `$apr1` as an environment variable!

### Step 3 — Path Routing (`PathPrefix`), `StripPrefix` & WebSockets
![Traefik PathPrefix and StripPrefix API Gateway](../../images/traefik_path_stripprefix.jpg)
> **Diagram Explanation:** Traefik routes multiple microservices under a single domain (`api.example.com`) using `Host(...) && PathPrefix(...)` and strips `/users` or `/orders` with `StripPrefix` before the request reaches each backend container.

When hosting multiple APIs under **one domain** (`api.example.com/users` and `api.example.com/orders`), backends usually expect `/` instead of `/users`. Combine `PathPrefix` with `StripPrefix`:
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.api-users.entrypoints=web"
  - "traefik.http.routers.api-users.rule=Host(`api.$MY_DOMAIN`) && PathPrefix(`/users`)"
  - "traefik.http.routers.api-users.middlewares=strip-users"
  - "traefik.http.middlewares.strip-users.stripprefix.prefixes=/users"
```
> 💡 **Rule Priority & WebSockets:**
> - **Automatic Priority:** Because `Host(\`api.example.com\`) && PathPrefix(\`/users\`)` is longer than `Host(\`api.example.com\`)`, Traefik automatically gives the specific path route higher priority!
> - **WebSockets (`ws://` / `wss://`):** Traefik v3 supports WebSocket upgrades (`Connection: Upgrade`, `Upgrade: websocket`) **automatically out of the box**—no extra middleware or Nginx-style `proxy_set_header` boilerplate is required!

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running, `curl` installed, and ports **`80`** & **`8080`** free.
- *(Optional)* `apache2-utils` (`htpasswd`) on host if customizing `users_credentials`—or use the `httpd:alpine` Docker one-liner included above.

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

**3. Try Part 2: Path Routing & `StripPrefix` (Single-Domain API Gateway)**
Start the multi-service path stack (`path-routing-docker-compose.yml`):
```bash
docker compose -f path-routing-docker-compose.yml up -d
curl -H "Host: api.example.com" http://127.0.0.1/users/profile
curl -H "Host: api.example.com" http://127.0.0.1/orders/42
```
**Output Expectation:** Look at the first line of `whoami`'s response—`/users/profile` arrives at `api-users` as `GET /profile HTTP/1.1` (and `/orders/42` arrives at `api-orders` as `GET /42 HTTP/1.1`), proving Traefik stripped the prefix cleanly!

**4. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- Go to **HTTP → Middlewares** and confirm **`auth-middleware@docker`**, **`strip-users@docker`** (`StripPrefix`), and **`strip-orders@docker`** are all listed.
- Go to **HTTP → Routers**, click **`whoami@docker`** or **`api-users@docker`**, and inspect the visual pipeline diagram!

**5. Teardown**
```bash
docker compose -f path-routing-docker-compose.yml down
docker compose -f whoami-docker-compose.yml down
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`users_credentials`](./users_credentials) — File containing hashed passwords
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Basic Traefik setup
- 🐳 [`whoami-docker-compose.yml`](./whoami-docker-compose.yml) — Test app protected by inline labels
- 🐳 [`nginx-docker-compose.yml`](./nginx-docker-compose.yml) — Test app protected by `users_credentials` file
- 🐳 [`path-routing-docker-compose.yml`](./path-routing-docker-compose.yml) — Multi-service `PathPrefix` + `StripPrefix` API gateway lab
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [HTTP Middlewares Overview](https://doc.traefik.io/traefik/middlewares/overview/)
- [BasicAuth Middleware](https://doc.traefik.io/traefik/middlewares/http/basicauth/)
- [StripPrefix Middleware](https://doc.traefik.io/traefik/middlewares/http/stripprefix/)

---

[⬅️ Chapter 03 — Local IP Routing](../03-local-ip-routing/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 05 — Let's Encrypt HTTP](../05-letsencrypt-http-challenge/README.md)