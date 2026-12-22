#!/usr/bin/env bash
# Creates the storage account for the Terraform state and initialises the backend.
# Run it once, from Azure Cloud Shell. It is safe to run again.
set -euo pipefail

location="${1:-belgiumcentral}"
group=rg-taskmanager-tfstate
subscription=$(az account show --query id -o tsv)
# A stable, globally unique name that does not reveal the subscription ID.
account="sttfstate$(printf '%s' "$subscription" | sha256sum | cut -c1-12)"

az group create --name "$group" --location "$location" --output none
az storage account create --name "$account" --resource-group "$group" --location "$location" \
  --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 \
  --allow-blob-public-access false --allow-shared-key-access false --output none
az storage account blob-service-properties update --account-name "$account" \
  --resource-group "$group" --enable-versioning true --output none

scope=$(az storage account show --name "$account" --resource-group "$group" --query id -o tsv)
az role assignment create --assignee-object-id "$(az ad signed-in-user show --query id -o tsv)" \
  --assignee-principal-type User --role "Storage Blob Data Contributor" --scope "$scope" --output none

for attempt in $(seq 12); do
  if az storage container create --name tfstate --account-name "$account" --auth-mode login --output none 2>/dev/null; then
    break
  fi
  [[ "$attempt" == 12 ]] && { echo "no access to the storage account" >&2; exit 1; }
  echo "Waiting for the role assignment..."
  sleep 10
done

cd "$(dirname "$0")/../infra/terraform"
export TF_VAR_subscription_id="$subscription"
terraform init -reconfigure -backend-config="storage_account_name=$account"
