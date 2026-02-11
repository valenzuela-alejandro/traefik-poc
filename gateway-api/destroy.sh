#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/__helpers/magic.sh"

clear
p "# 1) Destroy / cleanup"
pei "kubectl delete -f ./manifests/50-middleware.yaml --ignore-not-found=true"
pei "kubectl delete -f ./manifests/40-advance-httproute.yaml --ignore-not-found=true"
pei "kubectl delete -f ./manifests/30-canary-httproute.yaml --ignore-not-found=true"
pei "kubectl delete -f ./manifests/20-samples.yaml --ignore-not-found=true"
pei "kubectl delete -f ./manifests/10-gateway.yaml --ignore-not-found=true"
pe "# Done"
clear