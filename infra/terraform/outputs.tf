output "cluster_name" {
  value = azurerm_kubernetes_cluster.main.name
}

output "resource_group" {
  value = azurerm_resource_group.main.name
}

output "registry" {
  value = azurerm_container_registry.main.login_server
}

output "key_vault" {
  value = azurerm_key_vault.main.name
}

output "tenant_id" {
  value     = data.azurerm_client_config.current.tenant_id
  sensitive = true
}

output "github_client_id" {
  value     = azurerm_user_assigned_identity.github.client_id
  sensitive = true
}

output "app_client_ids" {
  value     = { for env, identity in azurerm_user_assigned_identity.app : env => identity.client_id }
  sensitive = true
}
