terraform {
  required_version = "~> 1.17.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "5.16.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
  }

  # The storage account name is passed by scripts/bootstrap-state.sh.
  backend "azurerm" {
    resource_group_name = "rg-taskmanager-tfstate"
    container_name      = "tfstate"
    key                 = "taskmanager.tfstate"
    use_azuread_auth    = true
  }
}

provider "azurerm" {
  subscription_id     = var.subscription_id
  storage_use_azuread = true

  features {}
}
