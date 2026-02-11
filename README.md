# Traefik PoC (AKS)

This PoC demonstrates using **NGINX Gateway Fabric (NGF)** as a **Kubernetes Gateway API** implementation on **AKS**, including:

- Installing **Gateway API experimental CRDs**
- Installing **NGF** (controller) via Helm
- Publishing a **Gateway** with TLS listeners
- Attaching **HTTPRoute** objects from a separate namespace
- Progressive delivery patterns (canary, header/query-based routing)
- Controller-specific policies (NGF `SnippetsFilter`)

---

## Folder layout

- [`helm/`](helm/values-aks.yaml)
    - Helm values used by NGF installation (AKS oriented)
- [`manifests/`](manifests/)
    - Gateway API objects + sample backends + NGF policy CRs
---

## NGF (NGINX Gateway Fabric) Concepts

### Gateway API objects

#### `GatewayClass`
A **cluster-scoped** resource that represents a *type of gateway controller*.

- In this PoC, NGF creates/manages a `GatewayClass` named `nginx` when installed.
- You can list it after installation:
    - `kubectl -n nginx-gateway get gatewayclass`

#### `Gateway`
A **data-plane entry point** (listeners, TLS config, and where to attach routes).

- This PoC creates a `Gateway` named `gateway-poc` in namespace `nginx-gateway`:
- It defines two HTTPS listeners:
    - `https-poc` for `poc.app.ngf.kpsazc.dgtl.kroger.com`
    - `https-flux` for `flux.app.ngf.kpsazc.dgtl.kroger.com`
- Important fields:
    - `spec.gatewayClassName: nginx` → binds this Gateway to NGF’s GatewayClass
    - `spec.listeners[].allowedRoutes.namespaces.from: All` → allows routes from any namespace
    - `spec.infrastructure.annotations` → AKS Service annotations (internal LB + health probe)

#### `HTTPRoute`
A **routing policy** that attaches to a Gateway listener and forwards traffic to backends.

---

## Demo flow

The demo is written in “demo-magic” style, but this README documents the **actual commands**.

### Step 0) Create TLS secrets
Applies demo TLS secrets used by the `Gateway` listeners.

```bash
kubectl apply -f ./manifests/00-tls-secrets.yaml
```

### Step 1) Install Gateway API experimental CRDs
Installs the Gateway API experimental CRDs (server-side apply):

```bash
kubectl apply --server-side -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.4.0/experimental-install.yaml
```

### Step 2) Install NGF via Helm
Installs NGF from the OCI Helm chart using AKS values:

```bash
helm upgrade --install ngf oci://ghcr.io/nginx/charts/nginx-gateway-fabric --version 2.3.0 -n nginx-gateway -f ./helm/values-aks.yaml
```

Validate:

```bash
kubectl -n nginx-gateway get gatewayclass,deploy,po,svc
```

### Step 3) Create sample app + Gateway API objects
Applies the foundational Gateway and demo apps/routes:

```bash
kubectl apply -f ./manifests/10-gateway.yaml
kubectl apply -f ./manifests/20-samples.yaml
kubectl apply -f ./manifests/30-httproute.yaml
```

Validate:

```bash
kubectl -n nginx-gateway get gatewayclass,gateway,deploy,svc
kubectl -n nginx-ngf-poc get httproute,deploy,svc
kubectl -n nginx-ngf-poc describe httproute ngf-route
```

### Step 4) Test traffic
Performs curls against the `/ngf` endpoint and prints the selected backend.

```bash
for i in {1..3}; do curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf | grep name; sleep 1; echo '---'; done
```

### Step 5) Canary deploy
Applies a canary HTTPRoute that splits traffic between v1 and v2.

```bash
kubectl apply -f ./manifests/40-canary-httproute.yaml
kubectl -n nginx-ngf-poc describe httproute ngf-route || true
for i in {1..15}; do curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf | grep name; sleep 1; echo '---'; done
```

File:
- [`manifests/40-canary-httproute.yaml`](manifests/40-canary-httproute.yaml:1)

### Step 6) Advanced routing
Demonstrates conditional routing to v2 using:
- a request header (`VERSION: v2`)
- a query parameter (`?VERSION=v2`)

```bash
kubectl apply -f ./manifests/50-advance-httproute.yaml
kubectl -n nginx-ngf-poc describe httproute ngf-route || true

curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf | grep name
curl -s -H "VERSION: v2" https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf | grep name
curl -s "https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf?VERSION=v2" | grep name
curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf | grep name
```

File:
- [`manifests/50-advance-httproute.yaml`](manifests/50-advance-httproute.yaml:1)

### Step 7) Custom policies
Applies NGF policy example that limits the body size.

```bash
kubectl apply -f ./manifests/60-custom-policies.yaml
curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf -X POST --data "good size payload"
curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/ngf -X POST --data "this payload is greater than fifty bytes by four bytes"
```

File:
- [`manifests/60-custom-policies.yaml`](manifests/60-custom-policies.yaml:1)

### Step 8) Flux dashboard route (existing app)
Applies an HTTPRoute for an existing NIC (Nginx Ingress Controller) service (weave-gitops) and opens the browser.

```bash
open -a "Microsoft Edge" "https://flux.c-hkzpf.kpsazc.dgtl.kroger.com" 
kubectl apply -f ./manifests/70-flux-httproute.yaml
kubectl -n weave-gitops-server describe httproute weave-gitops || true
open -a "Microsoft Edge" "https://flux.app.ngf.kpsazc.dgtl.kroger.com"
```

File:
- [`manifests/70-flux-httproute.yaml`](manifests/70-flux-httproute.yaml:1)

### Step 9) “Ingress annotations equivalent” (big headers + app-id)
This section intentionally applies a **good** then a **bad** “annotation-equivalent” configuration (via `SnippetsFilter`) so you can validate that:

- the snippets are being applied and take effect
- the same request **succeeds** with larger buffers and **fails** with smaller buffers

This section demonstrates replacing common ingress-nginx “annotation-style” behaviors using:

- **Standard Gateway API filters** where possible (e.g. `RequestHeaderModifier`)
- **NGF ExtensionRef** for controller-specific behavior (e.g. NGINX snippet injection)

Apply the “good” `SnippetsFilter` (larger proxy buffers):

```bash
kubectl apply -f ./manifests/80-snippetsfilter.yaml
kubectl describe snippetsfilter ngf-route-snippets -n nginx-ngf-poc
```

Apply a backend that returns a large `Set-Cookie` response header and a debug endpoint:

```bash
kubectl apply -f ./manifests/90-nginx-annotations.yaml
kubectl -n nginx-ngf-poc get httproute,deploy,svc
kubectl -n nginx-ngf-poc describe httproute ngf-route || true
```

Success validation (good buffers):

```bash
# should return "ok" (and not 502)
for i in {1..3}; do curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/proxy-buffer-size; sleep 1; echo '---'; done

# should return: x_app_id=APM0000000
for i in {1..3}; do curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/debug-app-id; sleep 1; echo '---'; done
```

Files:
- [`manifests/80-snippetsfilter.yaml`](manifests/80-snippetsfilter.yaml:1)
- [`manifests/90-nginx-annotations.yaml`](manifests/90-nginx-annotations.yaml:1)

What this backend provides:
- `/proxy-buffer-size`: returns a large `Set-Cookie` header (used to test proxy buffers)
    - See comment about cookie expiration attributes (e.g. `Max-Age=172800`) here:
        - [`manifests/90-nginx-annotations.yaml`](manifests/90-nginx-annotations.yaml:32)
- `/debug-app-id`: returns `x_app_id=$http_x_app_id` to prove header injection
    - [`manifests/90-nginx-annotations.yaml`](manifests/90-nginx-annotations.yaml:41)

How routing is configured:
- `/proxy-buffer-size` rule attaches `SnippetsFilter` using `ExtensionRef` (NGF-specific):
    - [`manifests/90-nginx-annotations.yaml`](manifests/90-nginx-annotations.yaml:128)
- `/debug-app-id` rule uses standard Gateway API `RequestHeaderModifier` to add `X-App-Id`:
    - [`manifests/90-nginx-annotations.yaml`](manifests/90-nginx-annotations.yaml:141)

Switch to a “limited buffers” `SnippetsFilter` to intentionally trigger failure:

```bash
kubectl apply -f ./manifests/99-snippetsfilter.yaml
kubectl describe snippetsfilter ngf-route-snippets -n nginx-ngf-poc
```

Generate traffic (expected failures / 502 depending on config):

```bash
# should return "502" (and not ok)
for i in {1..3}; do curl -s https://poc.app.ngf.kpsazc.dgtl.kroger.com/proxy-buffer-size; sleep 1; echo '---'; done
```

Confirm the dataplane logs show the error `upstream sent too big header`:

```bash
kubectl -n nginx-gateway logs -l app.kubernetes.io/name=gateway-poc-nginx -c nginx --since=30m --prefix 2>&1 | grep -E "upstream sent too big header|upstream"
```

---

## Cleanup

Run cleanup:

```bash
./destroy.sh
```

Or run the cleanup commands manually (same order as the script):

```bash
kubectl delete -f ./manifests/99-snippetsfilter.yaml --ignore-not-found=true
kubectl delete -f ./manifests/90-nginx-annotations.yaml --ignore-not-found=true
kubectl delete -f ./manifests/80-snippetsfilter.yaml --ignore-not-found=true
kubectl delete -f ./manifests/70-flux-httproute.yaml --ignore-not-found=true
kubectl delete -f ./manifests/60-custom-policies.yaml --ignore-not-found=true
kubectl delete -f ./manifests/50-advance-httproute.yaml --ignore-not-found=true
kubectl delete -f ./manifests/40-canary-httproute.yaml --ignore-not-found=true
kubectl delete -f ./manifests/30-httproute.yaml --ignore-not-found=true
kubectl delete -f ./manifests/20-samples.yaml --ignore-not-found=true
kubectl delete -f ./manifests/10-gateway.yaml --ignore-not-found=true
kubectl delete -f ./manifests/00-tls-secrets.yaml --ignore-not-found=true

helm uninstall ngf -n nginx-gateway || true
kubectl delete -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.4.0/experimental-install.yaml
```