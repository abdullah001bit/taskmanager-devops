#!/usr/bin/env bash
# Adds a few example tasks.
set -euo pipefail

base_url="${1:?usage: demo-tasks.sh <base-url>}"

while IFS='|' read -r status title description; do
  jq -n --arg status "$status" --arg title "$title" --arg description "$description" '$ARGS.named' |
    curl --fail --silent --show-error --output /dev/null \
      -H 'Content-Type: application/json' --data @- "$base_url/api/tasks"
done <<'TASKS'
done|Create the cluster with Terraform|State is kept in Azure Storage
done|Deploy with Argo CD|dev syncs on its own, prod waits for approval
done|Keep the database password in Key Vault|Pods read it with workload identity
in_progress|Watch the dashboards under load|Request rate, latency and errors in Grafana
in_progress|Practise a rollback|Return prod to the previous version
todo|Restore a database backup|Compare the row count before and after
todo|Write the postmortem|Cause, impact and follow-up
TASKS
