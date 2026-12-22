#!/usr/bin/env bash
# Installs the chart on the current kind cluster and checks that it really works.
# Needs the taskmanager-*:local images to be loaded into the cluster.
set -euo pipefail
cd "$(dirname "$0")/.."

TRAEFIK_CHART_VERSION=43.3.1
METRICS_SERVER_VERSION=v0.9.2
ns=dev

echo "--- Install the ingress controller and metrics-server"
helm install traefik oci://ghcr.io/traefik/helm/traefik --version "$TRAEFIK_CHART_VERSION" \
  --namespace traefik --create-namespace --set service.spec.type=ClusterIP --wait --timeout 3m
kubectl apply -f "https://github.com/kubernetes-sigs/metrics-server/releases/download/$METRICS_SERVER_VERSION/components.yaml"
# kind kubelets use self-signed certificates.
kubectl -n kube-system patch deployment metrics-server --type json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'

echo "--- Install the app"
kubectl create namespace "$ns"
kubectl -n "$ns" create secret generic taskmanager-db --from-literal=password="$(openssl rand -hex 16)"
helm install taskmanager deploy/helm/taskmanager --namespace "$ns" \
  --values deploy/helm/taskmanager/ci/kind-values.yaml --wait --timeout 4m
kubectl -n "$ns" get pods

echo "--- Smoke test through the ingress"
kubectl -n traefik port-forward service/traefik 8081:80 >/dev/null &
trap 'kill %1' EXIT
# A pod can be ready a moment before the ingress controller knows about it.
for path in / /api/version; do
  curl --fail --silent --output /dev/null --retry 30 --retry-delay 1 --retry-all-errors "http://localhost:8081$path"
done
./scripts/smoke-test.sh http://localhost:8081
if curl --fail --silent http://localhost:8081/metrics | grep -q http_requests_total; then
  echo "metrics must not be reachable through the ingress" >&2; exit 1
fi

echo "--- Network policy: only the backend reaches the database"
connect='import socket; socket.create_connection(("taskmanager-db", 5432), timeout=5)'
kubectl -n "$ns" exec deploy/taskmanager-backend -c backend -- python -c "$connect"
if kubectl -n "$ns" exec deploy/taskmanager-frontend -- nc -z -w 5 taskmanager-db 5432; then
  echo "the frontend must not reach the database" >&2; exit 1
fi

echo "--- Data survives a database restart"
id=$(curl -fsS -H 'Content-Type: application/json' -d '{"title":"keep me"}' http://localhost:8081/api/tasks | jq -er .id)
kubectl -n "$ns" delete pod taskmanager-db-0 --wait
kubectl -n "$ns" rollout status statefulset/taskmanager-db --timeout 2m
kubectl -n "$ns" wait --for=condition=Ready pod -l app.kubernetes.io/component=backend --timeout 1m
curl -fsS --retry 10 --retry-delay 2 --retry-all-errors "http://localhost:8081/api/tasks/$id" | jq -e '.title == "keep me"'

echo "--- A backup brings back deleted data"
./scripts/backup-db.sh "$ns" /tmp/taskmanager.dump
curl -fsS -X DELETE "http://localhost:8081/api/tasks/$id"
./scripts/restore-db.sh "$ns" /tmp/taskmanager.dump
curl -fsS "http://localhost:8081/api/tasks/$id" | jq -e '.title == "keep me"'

echo "--- The autoscaler can read CPU metrics"
kubectl -n "$ns" wait --for=condition=ScalingActive hpa/taskmanager-backend --timeout 3m
kubectl -n "$ns" get hpa
echo "All kind tests passed"
