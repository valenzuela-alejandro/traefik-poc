#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/__helpers/magic.sh"

clear
p "# Destroy / Cleanup"
pei "kubectl delete -f manifests/70-middleware-ingress-route.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/60-middlewares.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/50-canary-ingress-route-weight.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/40-traefik-service.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/30-canary-services.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/20-sample-ingress-route.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/10-sample-service.yaml --ignore-not-found=true"
pei "kubectl delete -f manifests/00-tls-options.yaml --ignore-not-found=true"
pe "# Done"
clear