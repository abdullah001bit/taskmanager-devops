#!/usr/bin/env bash
# Saves a compressed dump of the database of one environment.
set -euo pipefail

namespace="${1:?usage: backup-db.sh <namespace> <file>}"
file="${2:?usage: backup-db.sh <namespace> <file>}"

kubectl exec --namespace "$namespace" taskmanager-db-0 -- \
  sh -c 'pg_dump --username "$POSTGRES_USER" --format custom "$POSTGRES_DB"' > "$file"
kubectl exec --stdin --namespace "$namespace" taskmanager-db-0 -- pg_restore --list < "$file" >/dev/null
echo "Saved $(wc -c < "$file") bytes to $file"
