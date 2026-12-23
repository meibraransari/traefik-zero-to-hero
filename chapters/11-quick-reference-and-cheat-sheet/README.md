# ⚡ Chapter 11 — Quick Reference & Master Cheat Sheet

A comprehensive collection of Traefik's most used rules, boilerplates, and middleware configurations.


---

## 👶 Beginner's Explanation (ELI5)
> *A quick-reference **pocket guide** for everything you've learned. Like a dictionary for Traefik code.*

## 💡 Why do we need this?
> Because no one remembers exact YAML syntax for everything. You will copy and paste from this folder constantly.

---

## 🖼️ Architecture Diagram

![Docker Labels Cheat Sheet Diagram](../../images/traefik_cheat_sheet.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ The Docker Label Anatomy

```
traefik . http . routers . my-app . rule = Host(`app.com`)
   │        │       │         │       │          │
 (Core) (Protocol) (Type)   (Name) (Property)  (Value)
```

---

## ⚙️ Rule Syntax Cheat Sheet (Traefik v3)

| Match Type | Label Syntax | Example |
|------------|--------------|---------|
| **Domain** | ``Host(`app.com`)`` | Match exact domain |
| **Subdomains** | ``HostRegexp(`^[a-z]+\.app\.com$`)`` | Match regex domains (Go regex) |
| **Path** | ``Path(`/api`)`` | Exact path match `/api` |
| **Path Prefix** | ``PathPrefix(`/api`)`` | Matches `/api`, `/api/v1`, etc. |
| **Headers** | ``Header(`X-API-Key`, `123`)`` | Matches specific request headers |
| **Multiple Rules** | ``Host(`app.com`) && PathPrefix(`/api`)`` | AND logic combination |

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **None to browse:** This chapter is a reference library & copy-paste template collection.
- **When deploying the production template files:** Requires **Docker & Docker Compose v2**, `traefik_net`, `chmod 600 acme.json`, a domain DNS `A` record, and your real email address.

> ⚠️ **Don't Forget When Copying Templates — Update Domain Name & Email:**
> 1. **Domain Name in `.env`:** Set `MY_DOMAIN=yourdomain.com`.
> 2. **Email in [`traefik-production-template.yml`](./traefik-production-template.yml):** Replace `admin@example.com` with your real email:
> ```yaml
> certificatesResolvers:
>   lets-encr:
>     acme:
>       email: admin@example.com   # <-- Replace with your REAL email!
> ```

This chapter acts as a reference library. There is no stack to deploy here!

**What to do next:**
Keep the `CHEAT_SHEET.md` open in a side panel whenever you are building a new `docker-compose.yml` file to quickly copy-paste labels and syntax.
When copying `traefik-production-template.yml` and `docker-compose.template.yml` into a real project, remember to run:
```bash
cp -a .env.example .env
touch acme.json && chmod 600 acme.json
mkdir -p dynamic_conf
docker network create traefik_net || true
```

---

## 📁 Included Offline Example Stacks

- 📄 [`CHEAT_SHEET.md`](./CHEAT_SHEET.md) — Comprehensive offline label and syntax reference
- 📄 [`traefik-production-template.yml`](./traefik-production-template.yml) — Production-ready `traefik.yml` boilerplate
- 📄 [`common-middlewares.yml`](./common-middlewares.yml) — Reusable middlewares (security, compress, basicauth)
- 🐳 [`docker-compose.template.yml`](./docker-compose.template.yml) — Copy-paste template for new apps

---

## 📚 Official Traefik Documentation

- [Traefik Routers & Rule Syntax](https://doc.traefik.io/traefik/routing/routers/)
- [HTTP Middlewares Reference](https://doc.traefik.io/traefik/middlewares/overview/)
- [Configuration Providers Overview](https://doc.traefik.io/traefik/providers/overview/)

---

[⬅️ Chapter 10 — Troubleshooting](../10-troubleshooting-and-diagnostics/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 12 — TCP/UDP Routing](../12-tcp-udp-routing/README.md)