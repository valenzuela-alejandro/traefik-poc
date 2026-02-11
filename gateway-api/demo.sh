#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/__helpers/magic.sh"

clear
p "# 0) Install Gateway API CRDs from the Standard channel."
pe "kubectl apply -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.4.0/standard-install.yaml"

#pe "clear"
#p "# 1) Upgrade Traefik Helm Installation"
#pe "helm upgrade traefik traefik/traefik -n traefik --reuse-values -f helm/values.yaml"
#pe "kubectl -n traefik get all"

p "# 2) Install Gateway Object."
pe "kubectl apply -f ./manifests/10-gateway.yaml"

pe "clear"
p "# 3) Check Gateway objects are available"
pe "kubectl -n traefik get gatewayclass,gateway"

pe "clear"
p "# 4) Create a sample application + Gateway API objects"
pe "kubectl apply -f ./manifests/20-samples.yaml"
p "# Validate sample application + Gateway API objects"
pe "kubectl -n traefik-poc get httproute,deploy,svc"

pe "clear"
p "# Check if httproute is accepted"
pe "kubectl -n traefik-poc describe httproute traefik-route || true"

pe "clear"
p "# 5) Test traffic"
pe "for i in {1..3}; do curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik | grep name; sleep 1; echo '---'; done"

pe "clear"
p "# 6) Canary Deploy"
pe "kubectl apply -f ./manifests/30-canary-httproute.yaml"
pe "kubectl -n traefik-poc get httproute,deploy,svc"
p "# Check if httproute is accepted"
pe "kubectl -n traefik-poc describe httproute canary-traefik-route || true"

pe "clear"
p "# Test Canary traffic"
pe "for i in {1..15}; do curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik | grep name; sleep 1; echo '---'; done"

pe "clear"
p "# 7) Advance Routing"
pe "kubectl apply -f ./manifests/40-advance-httproute.yaml"
p "# Check if httproute is accepted"
pe "kubectl -n traefik-poc describe httproute advanced-traefik-route || true"

pe "clear"
p "# Test Advance Routing"
pe "curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik | grep name"
pei ""
pe "curl -s -H \"VERSION: v2\" https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik | grep name"
pei ""
pe "curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik?VERSION=v2 | grep name"
pei ""
pe "curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik | grep name"

pe "clear"
p "# 8) Middlewares (Annotations Equivalent)"
pe "kubectl apply -f ./manifests/50-middleware.yaml"
pe "kubectl describe -n traefik-poc middleware request-body"
pe "clear"
pe "curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik -X POST --data \"good size payload\""
pe "curl -s https://poc.app.tga.kpsazc.dgtl.kroger.com/traefik -X POST --data \"this payload is greater than fifty bytes by four bytes\""
pei ""
pe "# Done"
clear