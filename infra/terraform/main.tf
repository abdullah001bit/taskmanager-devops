locals {
  name = "taskmanager"
  tags = {
    project    = local.name
    managed-by = "terraform"
  }
}

data "azurerm_client_config" "current" {}

# Registry and vault names must be unique in all of Azure.
resource "random_string" "suffix" {
  length  = 6
  upper   = false
  special = false
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name}"
  location = var.location
  tags     = local.tags
}

resource "azurerm_consumption_budget_subscription" "monthly" {
  name            = "${local.name}-monthly"
  subscription_id = "/subscriptions/${var.subscription_id}"
  amount          = var.budget_amount
  time_grain      = "Monthly"

  time_period {
    start_date = var.budget_start
  }

  dynamic "notification" {
    for_each = [50, 80, 100]
    content {
      operator      = "GreaterThanOrEqualTo"
      threshold     = notification.value
      contact_roles = ["Owner"]
    }
  }
}
