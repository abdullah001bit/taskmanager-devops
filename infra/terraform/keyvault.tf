# No network rule, for the same reason as the API server in aks.tf. Access needs an Azure role.
#trivy:ignore:AZU-0013
resource "azurerm_key_vault" "main" {
  name                       = "kv-tasks-${random_string.suffix.result}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  soft_delete_retention_days = 7
  # Off on purpose, so terraform destroy removes this short-lived environment completely.
  purge_protection_enabled = false
  tags                     = local.tags
}

resource "azurerm_role_assignment" "operator_secrets" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# New role assignments take a while to reach the vault.
resource "time_sleep" "vault_role" {
  create_duration = "90s"
  triggers        = { role = azurerm_role_assignment.operator_secrets.id }
}

# Ephemeral passwords and write-only values never reach the plan or the state.
ephemeral "random_password" "db" {
  for_each = var.environments
  length   = 32
  special  = false
}

resource "azurerm_key_vault_secret" "db_password" {
  for_each         = var.environments
  name             = "db-password-${each.key}"
  key_vault_id     = azurerm_key_vault.main.id
  value_wo         = ephemeral.random_password.db[each.key].result
  value_wo_version = 1
  tags             = local.tags

  depends_on = [time_sleep.vault_role]
}

# One identity per environment. Each can read only its own secret.
resource "azurerm_user_assigned_identity" "app" {
  for_each            = var.environments
  name                = "id-${local.name}-${each.key}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "app" {
  for_each                  = var.environments
  name                      = "aks-${each.key}"
  user_assigned_identity_id = azurerm_user_assigned_identity.app[each.key].id
  issuer                    = azurerm_kubernetes_cluster.main.oidc_issuer_url
  audience                  = ["api://AzureADTokenExchange"]
  subject                   = "system:serviceaccount:${each.key}:taskmanager"
}

resource "azurerm_role_assignment" "app_secret" {
  for_each             = var.environments
  scope                = azurerm_key_vault_secret.db_password[each.key].resource_versionless_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.app[each.key].principal_id
  principal_type       = "ServicePrincipal"
}
