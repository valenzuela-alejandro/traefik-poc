#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/__helpers/magic.sh"

clear
p "# 0) Upgrade Traefik Helm Installation"
pe "helm upgrade traefik traefik/traefik -n traefik --reuse-values -f helm/values-int.yaml"
pe "clear"

p "# 1) Install TLS Configuration for Ingress"
pe "kubectl apply -f manifests/00-tls-options.yaml"
pe "kubectl -n traefik get tlsoptions.traefik.io"
pe "kubectl -n traefik get certificate"
pe "clear"

p "# 2) Install Initial Sample Services"
pe "kubectl apply -f manifests/10-sample-service.yaml"
pe "kubectl -n traefik get deploy,svc"
pe "clear"

p "# 3) Install Initial Sample IngressRoute"
pe "kubectl apply -f manifests/20-sample-ingress-route.yaml"
pe "sleep 30"
pe "kubectl -n traefik get ingressroute,deploy,svc"
pe "clear"

p "# 4) Test traffic"
pe "for i in {1..5}; do curl https://traefik-poc.kpsazc.dgtl.kroger.com/ | grep name; sleep 1; echo '---'; done"
pe "clear"

p "# 5) Install Initial Canary Services"
pe "kubectl delete -f manifests/20-sample-ingress-route.yaml"
pe "kubectl delete -f manifests/10-sample-service.yaml"
pe "kubectl apply -f manifests/30-canary-services.yaml"
pe "kubectl apply -f manifests/40-traefik-service.yaml"
pe "kubectl -n traefik get traefikservice,deploy,svc"
pe "clear"

p "# 6) Install Initial Canary IngressRoute"
pe "kubectl apply -f manifests/50-canary-ingress-route-weight.yaml"
pe "kubectl -n traefik get traefikservice,ingressroute,deploy,svc"
pe "clear"

p "# 7) Test Canary traffic"
pe "for i in {1..15}; do curl -s https://traefik-poc.kpsazc.dgtl.kroger.com/ | grep name; sleep 1; echo '---'; done"

p "# 8) Install Traefik Middleware"
pe "kubectl -n traefik apply -f manifests/60-middlewares.yaml"
pe "kubectl -n traefik get middleware"
pe "clear"

p "# 9) Install Middleware IngressRoute"
pe "kubectl apply -f manifests/70-middleware-ingress-route.yaml"
pe "kubectl -n traefik get middleware,traefikservice,ingressroute,deploy,svc"

p "# 10) Test Middlewares"
pe "curl -s https://traefik-poc.kpsazc.dgtl.kroger.com/ -X POST --data \"good size payload\" | grep name"
pe "curl -s https://traefik-poc.kpsazc.dgtl.kroger.com/ -X POST --data \"this payload is greater than fifty bytes by four bytes\"; echo"
pe "clear"