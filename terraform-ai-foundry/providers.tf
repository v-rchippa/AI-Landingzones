provider "azurerm" {
  subscription_id     = var.subscription_id
  storage_use_azuread = true

  features {
    cognitive_account {
      purge_soft_delete_on_destroy = false
    }
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
    resource_group {
      prevent_deletion_if_contains_resources = true
    }
  }
}

provider "azurerm" {
  alias           = "enterprise_dns"
  subscription_id = var.enterprise_private_dns_subscription_id

  # The shared hub is only read and joined to. Skipping provider registration avoids needing
  # subscription-wide Reader on the hub just to list resource providers. This works together with
  # ARM_PROVIDER_ENHANCED_VALIDATION=false (set in the workflow for non-Dev); either alone still lists them.
  resource_provider_registrations = "none"

  features {}
}

provider "azapi" {}
provider "random" {}
provider "time" {}
