#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

KEYS_DIR="../auth-module/secrets"

get() {
  local value
  value="$(grep -m1 "^$1=" .env | cut -d= -f2- | tr -d '\r')" || true
  if [ -z "$value" ]; then
    echo "В .env не задана переменная $1" >&2
    return 1
  fi
  printf '%s' "$value"
}

secret() {
  kubectl create secret generic "$@" -n marketplace --dry-run=client -o yaml | kubectl apply -f -
}

for file in .env "$KEYS_DIR/private_key.pem" "$KEYS_DIR/public_key.pem"; do
  [ -f "$file" ] || { echo "Не найден файл $file" >&2; exit 1; }
done

auth_db="$(get AUTH_DB_PASSWORD)"
user_db="$(get USER_DB_PASSWORD)"
order_db="$(get ORDER_DB_PASSWORD)"
mongo="$(get MONGODB_PASSWORD)"
order_user="$(get ORDER_DB_USERNAME)"
mongo_user="$(get MONGODB_USERNAME)"
sa_user="$(get SERVICE_ACCOUNT_USERNAME)"
sa_pass="$(get SERVICE_ACCOUNT_PASSWORD)"

kubectl apply -f kubernetes/namespace.yaml

secret auth-postgres-secret  --from-literal=POSTGRES_USER=authuser --from-literal=POSTGRES_PASSWORD="$auth_db"
secret user-postgres-secret  --from-literal=POSTGRES_USER=postgres --from-literal=POSTGRES_PASSWORD="$user_db"
secret order-postgres-secret --from-literal=POSTGRES_USER="$order_user" --from-literal=POSTGRES_PASSWORD="$order_db"
secret mongodb-secret        --from-literal=MONGO_INITDB_ROOT_USERNAME="$mongo_user" --from-literal=MONGO_INITDB_ROOT_PASSWORD="$mongo"
secret service-account-secret \
  --from-literal=SERVICE_ACCOUNT_USERNAME="$sa_user" \
  --from-literal=SERVICE_ACCOUNT_PASSWORD="$sa_pass"
secret auth-jwt-secret \
  --from-file=jwt_private_key="$KEYS_DIR/private_key.pem" \
  --from-file=jwt_public_key="$KEYS_DIR/public_key.pem"

grep '^ADMIN_' .env | tr -d '\r' > admin.tmp
trap 'rm -f admin.tmp' EXIT
secret auth-admin-secret --from-env-file=admin.tmp
