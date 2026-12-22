#!/usr/bin/env bash
# Replaces the database content of one environment with a dump. Everything newer than the dump is lost.
set -euo pipefail

namespace="${1:?usage: restore-db.sh <namespace> <file>}"
file="${2:?usage: restore-db.sh <namespace> <file>}"

kubectl exec --stdin --namespace "$namespace" taskmanager-db-0 -- \
  sh -c 'pg_restore --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" --clean --if-exists --single-transaction --exit-on-error' < "$file"
echo "Restored $namespace from $file"
