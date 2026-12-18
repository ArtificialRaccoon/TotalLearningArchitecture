#!/usr/bin/env bash
set -euo pipefail

# Installs cluster-level add-ons (cert-manager and Istio) using pinned Helm charts.
# Designed for a k3s cluster started with: --disable=traefik
#
# Usage:
#   ./scripts/install-cluster-addons.sh

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

CERT_MANAGER_VERSION="${CERT_MANAGER_VERSION:-v1.17.1}"
ISTIO_VERSION="${ISTIO_VERSION:-1.32.1}"

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Error: required command '$1' not found in PATH." >&2
    exit 1
  fi
}

require_cmd helm
require_cmd kubectl

echo "==> Adding Helm repositories..."
helm repo add jetstack https://charts.jetstack.io --force-update
helm repo add istio https://blob.istio.io/istio-release/charts --force-update
helm repo update

echo "==> Installing cert-manager (${CERT_MANAGER_VERSION})..."
helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager \
  --create-namespace \
  --version "${CERT_MANAGER_VERSION}" \
  --values "${REPO_ROOT}/platform/cert-manager/values.yaml" \
  --wait

echo "==> Installing Istio base (${ISTIO_VERSION})..."
helm upgrade --install istio-base istio/base \
  --namespace istio-system \
  --create-namespace \
  --version "${ISTIO_VERSION}" \
  --wait

echo "==> Installing istiod (${ISTIO_VERSION})..."
helm upgrade --install istiod istio/istiod \
  --namespace istio-system \
  --version "${ISTIO_VERSION}" \
  --values "${REPO_ROOT}/platform/istio/istiod-values.yaml" \
  --wait

echo "==> Installing Istio Ingress Gateway (${ISTIO_VERSION})..."
helm upgrade --install istio-ingressgateway istio/gateway \
  --namespace istio-system \
  --version "${ISTIO_VERSION}" \
  --values "${REPO_ROOT}/platform/istio/gateway-values.yaml" \
  --wait

echo "==> Cluster add-ons installed successfully."
echo "Next step: kubectl apply -k environments/local"

