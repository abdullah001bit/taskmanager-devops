#!/usr/bin/env bash
# Installs Argo CD on the cluster and hands everything else over to it.
# Run it from Azure Cloud Shell after terraform apply.
set -euo pipefail

deploy_key="${1:?usage: bootstrap-cluster.sh <read-only-deploy-key-file>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
ARGOCD_CHART_VERSION=10.20.12

output() { terraform -chdir="$root/infra/terraform" output "$@"; }

az aks get-credentials --resource-group "$(output -raw resource_group)" \
  --name "$(output -raw cluster_name)" --overwrite-existing
kubelogin convert-kubeconfig --login azurecli

helm upgrade --install argocd argo-cd --repo https://argoproj.github.io/argo-helm \
  --version "$ARGOCD_CHART_VERSION" --namespace argocd --create-namespace \
  --values "$root/deploy/argocd/values.yaml" --wait --timeout 10m

# Argo CD reads the private repository with a read-only deploy key.
kubectl --namespace argocd create secret generic taskmanager-repo --dry-run=client --output yaml \
  --from-literal=type=git \
  --from-literal=url=git@github.com:abdullah001bit/taskmanager-devops.git \
  --from-file=sshPrivateKey="$deploy_key" |
  kubectl label --local --filename - argocd.argoproj.io/secret-type=repository --output yaml |
  kubectl apply --filename -

kubectl create namespace monitoring --dry-run=client --output yaml | kubectl apply --filename -
if ! kubectl --namespace monitoring get secret grafana-admin >/dev/null 2>&1; then
  kubectl --namespace monitoring create secret generic grafana-admin \
    --from-literal=user=admin --from-literal=password="$(openssl rand -base64 24)"
fi

kubectl apply --filename "$root/deploy/argocd/root.yaml"

REGISTRY=$(output -raw registry)
KEY_VAULT=$(output -raw key_vault)
TENANT_ID=$(output -raw tenant_id)
export REGISTRY KEY_VAULT TENANT_ID
for ENVIRONMENT in dev prod; do
  CLIENT_ID=$(output -json app_client_ids | jq -er --arg env "$ENVIRONMENT" '.[$env]')
  # dev follows Git on its own. prod waits for a manual sync, which also allows a rollback.
  SYNC_MODE='automated: { prune: true, selfHeal: true }'
  [[ "$ENVIRONMENT" == prod ]] && SYNC_MODE='automated: null'
  export ENVIRONMENT CLIENT_ID SYNC_MODE
  envsubst < "$root/deploy/argocd/taskmanager.yaml.tpl" | kubectl apply --filename -
done
