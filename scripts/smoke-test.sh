#!/usr/bin/env bash
# Creates, updates and deletes one task through the public entry point.
set -euo pipefail

base_url="${1:?usage: smoke-test.sh <base-url>}"
call() { curl --fail --silent --show-error --max-time 10 -H 'Content-Type: application/json' "$@"; }

call "$base_url/" | grep -q '<title>Task Manager</title>'
id=$(call "$base_url/api/tasks" -d '{"title":"smoke test"}' | jq -er .id)
call -X PATCH "$base_url/api/tasks/$id" -d '{"status":"done"}' | jq -e '.status == "done"' >/dev/null
call -X DELETE "$base_url/api/tasks/$id"
status=$(curl --silent --output /dev/null --write-out '%{http_code}' "$base_url/api/tasks/$id")
[[ "$status" == 404 ]] || { echo "expected 404 after delete, got $status" >&2; exit 1; }
echo "Smoke test passed: $base_url"
