provider "azurerm" {
  features {}

  subscription_id = var.subscription_id
}

provider "azurerm" {
  alias = "foundry"

  features {}

  subscription_id = var.external_foundry_subscription_id != "" ? var.external_foundry_subscription_id : var.subscription_id

  # Only a role assignment is made in the Foundry subscription. Skipping provider registration avoids
  # needing subscription-wide Reader there just to list resource providers. This works together with
  # ARM_PROVIDER_ENHANCED_VALIDATION=false (set in the workflow for non-Dev); either alone still lists them.
  resource_provider_registrations = "none"
}

provider "azurerm" {
  alias = "enterprise_dns"
  # Falls back to the primary subscription when enterprise DNS lookup is disabled
  # (use_enterprise_private_dns = false / standalone Private DNS mode) so the
  # provider still has a valid subscription_id even though no data sources
  # using this alias will actually be instantiated (for_each is empty).
  subscription_id = var.enterprise_private_dns_subscription_id != "" ? var.enterprise_private_dns_subscription_id : var.subscription_id

  # The shared hub is only read. Skipping provider registration avoids needing subscription-wide Reader
  # on the hub just to list resource providers. This works together with
  # ARM_PROVIDER_ENHANCED_VALIDATION=false (set in the workflow for non-Dev); either alone still lists them.
  resource_provider_registrations = "none"

  features {}
}