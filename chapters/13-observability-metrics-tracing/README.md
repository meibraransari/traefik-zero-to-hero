# 📊 Chapter 13 — Observability: Metrics, Tracing & Access Logs

Production deployments require complete visibility into traffic rates, request latency, error distribution, and distributed service dependencies. Traefik provides built-in exporters for **Prometheus**, **OpenTelemetry / Jaeger Tracing**, and **Structured JSON Access Logs**.


---

## 👶 Beginner's Explanation (ELI5)
> *Adding a **control room** with massive screens showing you exactly how many visitors are entering the building, which rooms are getting the most traffic, and how fast they are walking (response times).*

## 💡 Why do we need this?
> To visually monitor the health of your servers using gorgeous Grafana dashboards and instantly spot if an app is slowing down.

---

## 🖼️ Architecture Diagram

![Observability and Metrics Architecture](../../images/traefik_observability.jpg)
> **Diagram Explanation:** A high-level technical visualization of the concepts discussed in this chapter.

---

---

## 🏗️ Observability Architecture

```
                      ┌──────────────────────────────────────────────┐
                      │              Traefik Proxy                   │
                      │  • Port 80 / 443 Traffic                     │
                      │  • Internal Scrape Port (:8082)              │
                      └───────┬───────────────────┬───────────┬──────┘
                              │                   │           │
                     (Metrics Scrape)         (OTLP gRPC) (JSON File)
                              │                   │           │
                              ▼                   ▼           ▼
                      ┌───────────────┐   ┌───────────────┐ ┌───────────────┐
                      │  Prometheus   │   │ Jaeger / OTel │ │  Access Logs  │
                      │  (Port 9090)  │   │ (Port 16686)  │ │ (/var/log/..) │
                      └───────┬───────┘   └───────────────┘ └───────────────┘
                              │
                              ▼
                      ┌───────────────┐
                      │    Grafana    │
                      │  (Port 3000)  │
                      └───────────────┘
```

---

## 1. 📈 Prometheus Metrics Configuration

Enable Prometheus scraping in `traefik.yml`:

```yaml
metrics:
  prometheus:
    entryPoint: metrics      # Internal port :8082
    addEntryPointsLabels: true
    addRoutersLabels: true
    addServicesLabels: true
    buckets:
      - 0.05
      - 0.1
      - 0.3
      - 1.2
      - 5.0
```

Prometheus can scrape endpoints at `http://traefik:8082/metrics`.

---

## 2. 🔍 Distributed Tracing (OpenTelemetry & Jaeger)

Track request lifecycles across microservices:

```yaml
tracing:
  serviceName: "traefik"
  otlp:
    grpc:
      endpoint: "jaeger:4317"
      insecure: true
```

---

## 3. 📜 Structured Access Logs with Filtering

Capture detailed transaction logs formatted in JSON while filtering out noisy health checks:

```yaml
accessLog:
  filePath: "/var/log/traefik/access.log"
  format: json
  bufferingSize: 100
  filters:
    statusCodes:
      - "400-499"   # Client errors
      - "500-599"   # Server errors
    retryAttempts: true
    minDuration: "10ms"
  fields:
    defaultMode: keep
    headers:
      defaultMode: keep
      names:
        User-Agent: keep
        Authorization: redact
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **100% Local Lab (No domain needed).**
- **Docker & Docker Compose v2** running with any previous `traefik` container stopped.
- Free host ports **`80`**, **`8080`** (Dashboard), **`8082`** (Metrics), **`9090`** (Prometheus), **`3000`** (Grafana), **`16686`** (Jaeger UI), and **`4317`** (OTLP gRPC).

**1. Prepare & Start the Stack**
```bash
cp -a .env.example .env
docker network create traefik_net || true
docker compose -f traefik-docker-compose.yml up -d
```

**2. Test the Control Room**
- **Raw Metrics:** Run `curl -s http://127.0.0.1:8082/metrics | head -n 20` to verify Traefik's Prometheus exporter is emitting live metrics.
- **Prometheus:** Navigate to `http://localhost:9090` (Status → Targets: `traefik:8082` should show `UP`).
- **Grafana:** Navigate to `http://localhost:3000` (`admin` / `admin`) and add Prometheus (`http://prometheus:9090`) as a data source.
- **Jaeger:** Navigate to `http://localhost:16686`. Send a few web requests to your apps, then search Jaeger to see a visual timeline of exactly how long Traefik took to process the request!

**3. 🔍 Inspect in Traefik Dashboard**
Open **`http://127.0.0.1:8080/dashboard/`**:
- On the **Overview** page, check the **Features** section at the bottom—confirm **Metrics (Prometheus)**, **Tracing (OTLP)**, and **AccessLog** all show as **enabled**!
- Also check **EntryPoints** to verify the `metrics (:8082)` entrypoint is active.

**4. Teardown**
```bash
docker compose -f traefik-docker-compose.yml down
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik.yml`](./traefik.yml) — Production static config with metrics & tracing
- 🐳 [`traefik-docker-compose.yml`](./traefik-docker-compose.yml) — Traefik + Prometheus + Jaeger stack
- 📊 [`prometheus.yml`](./prometheus.yml) — Scraper target configuration
- 🔒 [`.env.example`](./.env.example)

---

## 📚 Official Traefik Documentation

- [Metrics Overview (Prometheus & OpenTelemetry)](https://doc.traefik.io/traefik/observability/metrics/overview/)
- [Distributed Tracing Overview](https://doc.traefik.io/traefik/observability/tracing/overview/)
- [Traefik Process Logs](https://doc.traefik.io/traefik/observability/logs/)
- [HTTP Access Logs](https://doc.traefik.io/traefik/observability/access-logs/)

---

[⬅️ Chapter 12 — TCP & UDP Routing](../12-tcp-udp-routing/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 14 — SSO & ForwardAuth](../14-sso-forwardauth-authelia/README.md)
