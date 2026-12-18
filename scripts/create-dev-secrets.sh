#!/usr/bin/env bash
set -euo pipefail

# Creates local development secrets for Postgres, Keycloak, and CaSS with
# matching cross-service credentials.
#
# WARNING: For local/dev testing only. Do NOT use this script in production;
# use External Secrets Operator, Sealed Secrets, or SOPS instead.
#
# Usage:
#   ./scripts/create-dev-secrets.sh          # Create missing secrets (idempotent)
#   ./scripts/create-dev-secrets.sh --force  # Regenerate and overwrite all dev secrets

FORCE=false
if [[ "${1:-}" == "--force" ]]; then
  FORCE=true
fi

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Error: required command '$1' not found in PATH." >&2
    exit 1
  fi
}

require_cmd kubectl
require_cmd openssl

rand_secret() {
  openssl rand -hex 24
}

ensure_namespace() {
  local ns="$1"
  if ! kubectl get namespace "${ns}" >/dev/null 2>&1; then
    kubectl create namespace "${ns}"
    kubectl label namespace "${ns}" istio-injection=enabled --overwrite
  fi
}

secret_exists() {
  local ns="$1"
  local name="$2"
  kubectl get secret "${name}" -n "${ns}" >/dev/null 2>&1
}

read_secret_key() {
  local ns="$1"
  local name="$2"
  local key="$3"
  kubectl get secret "${name}" -n "${ns}" -o "jsonpath={.data['${key}']}" | base64 -d
}

echo "==> Ensuring target namespaces exist..."
ensure_namespace postgres
ensure_namespace keycloak
ensure_namespace cass

# Reuse existing shared values when not forcing, so cross-service secrets stay in sync.
if [[ "${FORCE}" == "false" ]] && secret_exists postgres postgres-secret; then
  echo "  - postgres/postgres-secret already exists; reusing existing DB credentials."
  POSTGRES_USER="$(read_secret_key postgres postgres-secret postgres-user)"
  POSTGRES_PASSWORD="$(read_secret_key postgres postgres-secret postgres-password)"
  KEYCLOAK_DB_PASSWORD="$(read_secret_key postgres postgres-secret keycloak-db-password)"
else
  POSTGRES_USER="${POSTGRES_USER:-postgres}"
  POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-$(rand_secret)}"
  KEYCLOAK_DB_PASSWORD="${KEYCLOAK_DB_PASSWORD:-$(rand_secret)}"

  echo "==> Creating postgres/postgres-secret..."
  kubectl create secret generic postgres-secret \
    --namespace postgres \
    --from-literal="postgres-user=${POSTGRES_USER}" \
    --from-literal="postgres-password=${POSTGRES_PASSWORD}" \
    --from-literal="keycloak-db-password=${KEYCLOAK_DB_PASSWORD}" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

if [[ "${FORCE}" == "false" ]] && secret_exists keycloak keycloak-db-secret; then
  echo "  - keycloak/keycloak-db-secret already exists; skipping."
else
  echo "==> Creating keycloak/keycloak-db-secret..."
  kubectl create secret generic keycloak-db-secret \
    --namespace keycloak \
    --from-literal="password=${KEYCLOAK_DB_PASSWORD}" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

if [[ "${FORCE}" == "false" ]] && secret_exists keycloak keycloak-admin-secret; then
  echo "  - keycloak/keycloak-admin-secret already exists; skipping."
else
  KEYCLOAK_ADMIN_USER="${KEYCLOAK_ADMIN_USER:-admin}"
  KEYCLOAK_ADMIN_PASSWORD="${KEYCLOAK_ADMIN_PASSWORD:-$(rand_secret)}"

  echo "==> Creating keycloak/keycloak-admin-secret..."
  kubectl create secret generic keycloak-admin-secret \
    --namespace keycloak \
    --from-literal="username=${KEYCLOAK_ADMIN_USER}" \
    --from-literal="password=${KEYCLOAK_ADMIN_PASSWORD}" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

if [[ "${FORCE}" == "false" ]] && secret_exists keycloak keycloak-clients-secret; then
  echo "  - keycloak/keycloak-clients-secret already exists; reusing CaSS client secret."
  CASS_OIDC_CLIENT_SECRET="$(read_secret_key keycloak keycloak-clients-secret cass-client-secret)"
else
  CASS_OIDC_CLIENT_SECRET="${CASS_OIDC_CLIENT_SECRET:-$(rand_secret)}"

  echo "==> Creating keycloak/keycloak-clients-secret..."
  kubectl create secret generic keycloak-clients-secret \
    --namespace keycloak \
    --from-literal="cass-client-secret=${CASS_OIDC_CLIENT_SECRET}" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

if [[ "${FORCE}" == "false" ]] && secret_exists cass cass-oidc-secret; then
  echo "  - cass/cass-oidc-secret already exists; skipping."
else
  echo "==> Creating cass/cass-oidc-secret..."
  kubectl create secret generic cass-oidc-secret \
    --namespace cass \
    --from-literal="client-secret=${CASS_OIDC_CLIENT_SECRET}" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

echo ""
echo "==> Dev secrets ready."
echo "To inspect the Keycloak admin password:"
echo "  kubectl get secret keycloak-admin-secret -n keycloak -o jsonpath='{.data.password}' | base64 -d; echo"
