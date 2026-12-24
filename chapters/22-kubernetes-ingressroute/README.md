# ☸️ Chapter 22 — Kubernetes (K3s) & CRDs (IngressRoute)

While this guide focuses heavily on Docker Compose, Traefik is the default Ingress Controller for **K3s** and heavily utilized in enterprise **Kubernetes**. In Kubernetes, Traefik uses Custom Resource Definitions (CRDs) like `IngressRoute` instead of Docker labels.


---

## 👶 Beginner's Explanation (ELI5)
> *Instead of managing one office building (Docker Compose), you are managing an **entire city of skyscrapers (Kubernetes)**. Traefik scales up to manage the traffic for the entire city using specialized `IngressRoute` blueprints.*

## 💡 Why do we need this?
> When you outgrow a single server and need an enterprise-grade cluster with zero downtime and automatic horizontal scaling.

---

---

## 🖼️ Architecture Diagram

![Traefik Kubernetes CRD Architecture](../../images/traefik_kubernetes_crd.jpg)
> **Diagram Explanation:** Traefik watches the Kubernetes API Server for `traefik.io/v1alpha1` CRDs (`IngressRoute` and `Middleware`) and routes incoming cluster traffic to `whoami-service` across multiple application pods.

---

## 🏗️ Kubernetes Routing Flow

```
[ Inbound Request ]
        │
┌───────▼───────┐
│ Traefik (Pod) │ ─── Reads Kubernetes API (IngressRoute CRDs)
└───────┬───────┘
        │
┌───────▼───────┐
│  K8s Service  │
└───────┬───────┘
        │
┌───────▼───────┐
│ App Pod (1/3) │ ─── Load balanced natively across pods
└───────────────┘
```

---

## ⚙️ Configuration Setup

### Example `IngressRoute` YAML
Instead of putting labels on containers, you define an `IngressRoute` object that links to a Kubernetes `Service`:

```yaml
apiVersion: traefik.io/v1alpha1
kind: IngressRoute
metadata:
  name: whoami-ingressroute
  namespace: default
spec:
  entryPoints:
    - websecure
  routes:
    - match: Host(`k8s.example.com`)
      kind: Rule
      services:
        - name: whoami-service
          port: 80
  tls:
    certResolver: lets-encr
```

---

## 🚀 Demo Time: Step-by-Step Practical

### Prerequisites (Before Starting)
- **Kubernetes Cluster:** A running K3s, Kind, Minikube, or managed Kubernetes cluster with **`kubectl`** configured.
- **Traefik Installed in Cluster:** Traefik v3 deployed with the `kubernetesCRD` provider and `traefik.io/v1alpha1` CRDs (`IngressRoute`, `Middleware`) available.

**1. Apply the Manifests (Requires a K8s/K3s cluster)**
```bash
kubectl apply -f 01-deployment.yaml
kubectl apply -f 02-ingressroute.yaml
kubectl apply -f 03-middleware.yaml
```

**2. Test the `IngressRoute` (and Optional BasicAuth Middleware)**
Find your Traefik LoadBalancer/NodePort IP with `kubectl get svc -A | grep traefik`, or forward port `8000` (`web` entrypoint) locally for a quick test:
```bash
# Option A: Using Traefik Service External/Cluster IP:
kubectl get svc -A | grep traefik
curl -i -H "Host: k8s.example.com" http://<TRAEFIK_SERVICE_IP>

# Option B (Kind / Local test without LoadBalancer): forward Traefik pod web port 8000 -> localhost:8088
# kubectl port-forward -n kube-system deployment/traefik 8088:8000
# curl -i -H "Host: k8s.example.com" http://127.0.0.1:8088
```
*(Optional BasicAuth test: uncomment lines 14–16 in [`02-ingressroute.yaml`](./02-ingressroute.yaml), run `kubectl apply -f 02-ingressroute.yaml`, and test with `curl -i -u admin:password -H "Host: k8s.example.com" http://<TRAEFIK_SERVICE_IP>`!)*

**3. 🔍 Inspect in Traefik Dashboard (via `kubectl port-forward`)**
Even on Kubernetes, Traefik exposes the exact same Dashboard! Forward the Traefik pod's admin port (`9000` in official Helm chart / `8080` in K3s) to your machine:
```bash
kubectl port-forward -n kube-system deployment/traefik 8080:9000
# Or if Traefik is in the traefik namespace:
# kubectl port-forward -n traefik deployment/traefik 8080:9000
```
Open **`http://127.0.0.1:8080/dashboard/`** and check **HTTP → Routers** (`default-whoami-ingress-*@kubernetescrd`) and **HTTP → Middlewares** (`default-test-auth@kubernetescrd`)!

**4. Teardown**
```bash
kubectl delete -f 01-deployment.yaml
kubectl delete -f 02-ingressroute.yaml
kubectl delete -f 03-middleware.yaml
```

---

## 📁 Included Offline Example Stacks

- 📄 [`01-deployment.yaml`](./01-deployment.yaml) — Kubernetes App Deployment & Service
- 📄 [`02-ingressroute.yaml`](./02-ingressroute.yaml) — Traefik IngressRoute definition
- 📄 [`03-middleware.yaml`](./03-middleware.yaml) — Kubernetes Traefik Middleware (BasicAuth)

---

## 📚 Official Traefik Documentation

- [Kubernetes CRD Provider (IngressRoute & Middleware)](https://doc.traefik.io/traefik/providers/kubernetes-crd/)
- [HTTP Middlewares Reference](https://doc.traefik.io/traefik/middlewares/overview/)

---

[⬅️ Chapter 21 — Tailscale](../21-tailscale-integration/README.md) | [🏠 Master Index](../../README.md) | [➡️ Next: Chapter 23 — K8s Gateway API & NGINX Migration](../23-kubernetes-gateway-api-and-nginx-migration/README.md)
