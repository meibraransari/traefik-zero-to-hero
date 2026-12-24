# 🧭 Chapter 23 — Kubernetes Gateway API & Ingress NGINX Migration

In Traefik v3.8, Kubernetes support goes well beyond `IngressRoute` CRDs. Traefik natively implements the **Kubernetes Gateway API (v1.7)**—the official successor to Kubernetes `Ingress`—and includes a production-ready **Ingress NGINX Provider** to migrate seamlessly off `ingress-nginx` without rewriting manifests.

---

## 👶 Beginner's Explanation (ELI5)
> *Imagine the city standardized all building blueprints (**Gateway API**) so you aren't locked into one architect. Better yet, if you already have hundreds of old blueprints written for another architect (**Ingress NGINX**), Traefik now speaks their language natively and reads them without translation!*

## 💡 Why do we need this?
> - **Gateway API** is the modern, role-oriented Kubernetes standard separating infrastructure (`Gateway`) from application routing (`HTTPRoute`).
> - **Ingress NGINX Provider** lets teams migrate away from the retiring `ingress-nginx` controller with zero manifest rewrites across **85+ NGINX annotations**.

---

## 🖼️ Architecture Diagram

![Traefik Kubernetes Gateway API & Ingress NGINX Migration](../../images/traefik_k8s_gateway_nginx.jpg)
> **Diagram Explanation:** Traefik v3.8 unifies modern Kubernetes Gateway API resources (`GatewayClass`, `Gateway`, `HTTPRoute`) and legacy `Ingress` manifests containing `nginx.ingress.kubernetes.io/*` annotations inside one proxy controller.

---

## 🏗️ Gateway API vs Ingress NGINX Provider Flow

```
[ Kubernetes Cluster ]
       │
       ├──▶ [ GatewayClass / Gateway / HTTPRoute ] ──▶ providers.kubernetesGateway
       │
       └──▶ [ Ingress (nginx.ingress.kubernetes.io/*) ] ──▶ providers.kubernetesIngressNGINX
                                                                   │
                                                                   ▼
                                                      [ Traefik v3.8.2 Proxy ]
```

---

## ⚙️ Configuration Setup

### 1. Enable Providers in Helm (`traefik-helm-values.yaml`)
> ⚠️ **Important:** When enabling `kubernetesIngressNGINX`, disable the standard `kubernetesIngress` provider (or isolate via `ingressClassByName`) so both providers don't fight over the same `Ingress` objects.

```yaml
providers:
  kubernetesGateway:
    enabled: true
  kubernetesIngressNGINX:
    enabled: true
    ingressClassByName: true
  kubernetesIngress:
    enabled: false
```

### 2. Gateway API (`GatewayClass`, `Gateway`, `HTTPRoute`)
Defined in [`01-gateway.yaml`](./01-gateway.yaml) and [`02-httproute.yaml`](./02-httproute.yaml).

### 3. Zero-Rewrite Ingress NGINX Migration
Defined in [`03-ingress-nginx-migration.yaml`](./03-ingress-nginx-migration.yaml), supporting annotations such as `nginx.ingress.kubernetes.io/rewrite-target`, `ssl-redirect`, `proxy-body-size`, and `limit-rps`.

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Kubernetes Cluster & Tools:** A running Kubernetes/K3s cluster with both **`kubectl`** and **`helm` v3** installed.
- **Gateway API CRDs:** Install the Kubernetes Gateway API CRDs **before** applying `Gateway` and `HTTPRoute`:
  ```bash
  kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.2.0/standard-install.yaml
  ```

**1. Install / Upgrade Traefik via Helm & Deploy Backend `whoami-service`**
*(Both `02-httproute.yaml` and `03-ingress-nginx-migration.yaml` route to `whoami-service` from Chapter 22—apply `01-deployment.yaml` first so the backend exists!)*
```bash
helm repo add traefik https://traefik.github.io/charts
helm repo update
helm upgrade --install traefik traefik/traefik -f traefik-helm-values.yaml

kubectl apply -f ../22-kubernetes-ingressroute/01-deployment.yaml
```

**2. Apply Gateway API & Migrated Ingress Manifests**
```bash
kubectl apply -f 01-gateway.yaml
kubectl apply -f 02-httproute.yaml
kubectl apply -f 03-ingress-nginx-migration.yaml
```

**3. Verify Routing**
```bash
kubectl get gateway,httproute,ingress
kubectl get svc traefik
curl -i -H "Host: gateway.example.com" http://<TRAEFIK_SERVICE_IP>
curl -i -H "Host: migrated.example.com" http://<TRAEFIK_SERVICE_IP>
```

**4. 🔍 Inspect in Traefik Dashboard (via `kubectl port-forward`)**
```bash
kubectl port-forward deployment/traefik 8080:9000
```
Open **`http://127.0.0.1:8080/dashboard/`**:
- Under **Overview → Providers**, verify both **`KubernetesGateway`** and **`KubernetesIngressNGINX`** are enabled!
- Under **HTTP → Routers**, look for your `@kubernetesgateway` (`HTTPRoute`) and `@kubernetesingressnginx` (`Ingress`) routes side by side!

**5. Teardown**
```bash
kubectl delete -f 03-ingress-nginx-migration.yaml
kubectl delete -f 02-httproute.yaml
kubectl delete -f 01-gateway.yaml
```

---

## 📁 Included Offline Example Stacks

- 📄 [`traefik-helm-values.yaml`](./traefik-helm-values.yaml) — Helm values enabling Gateway API + Ingress NGINX provider
- 📄 [`01-gateway.yaml`](./01-gateway.yaml) — `GatewayClass` and `Gateway` definitions
- 📄 [`02-httproute.yaml`](./02-httproute.yaml) — `HTTPRoute` with path and header matching
- 📄 [`03-ingress-nginx-migration.yaml`](./03-ingress-nginx-migration.yaml) — Existing NGINX `Ingress` manifest handled natively by Traefik

---

## 📚 Official Traefik Documentation

- [Kubernetes Gateway API Provider](https://doc.traefik.io/traefik/providers/kubernetes-gateway/)
- [Kubernetes Ingress NGINX Migration Provider](https://doc.traefik.io/traefik/providers/kubernetes-ingress-nginx/)
- [Standard Kubernetes Ingress Provider](https://doc.traefik.io/traefik/providers/kubernetes-ingress/)

---

[⬅️ Chapter 22 — Kubernetes IngressRoute](../22-kubernetes-ingressroute/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 24 — Web Middlewares & CLI Patterns](../24-cors-errorpages-and-cli-patterns/README.md)
