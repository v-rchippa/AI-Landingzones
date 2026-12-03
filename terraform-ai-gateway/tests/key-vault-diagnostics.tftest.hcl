mock_provider "azurerm" {
  mock_resource "azurerm_key_vault" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.KeyVault/vaults/kvtest"
    }
  }
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_types = ["AuditEvent", "AzurePolicyEvaluationDetails"]
      metrics            = ["AllMetrics"]
    }
  }
  mock_resource "azurerm_monitor_diagnostic_setting" {
    defaults = {
      enabled_metric = []
    }
  }
  mock_resource "azurerm_private_endpoint" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateEndpoints/test"
    }
  }
}
mock_provider "azapi" {
  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Cache/redisEnterprise/redistest"
    }
  }
}
mock_provider "time" {}
mock_provider "random" {}

variables {
  resource_group_name           = "test"
  location                      = "westus3"
  tags                          = {}
  key_vault_name                = "kvtest"
  key_vault_sku                 = "standard"
  tenant_id                     = "00000000-0000-0000-0000-000000000002"
  deployer_object_id            = "00000000-0000-0000-0000-000000000003"
  managed_identity_principal_id = "00000000-0000-0000-0000-000000000004"
  managed_identity_id           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test"
  subnet_id                     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
  vnet_id                       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
  dns_zone_id_key_vault         = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net"
  log_analytics_id              = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
  public_network_access_enabled = false
  purge_protection_enabled      = false
  rbac_authorization_enabled    = true
  enable_diagnostics            = true
}

run "key_vault_diagnostics_use_exact_scope_and_supported_categories" {
  command = apply
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/security"
  }
  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.key_vault) == 1 &&
      azurerm_monitor_diagnostic_setting.key_vault[0].target_resource_id == azurerm_key_vault.citadel.id &&
      azurerm_monitor_diagnostic_setting.key_vault[0].log_analytics_workspace_id == var.log_analytics_id &&
      toset([for log in azurerm_monitor_diagnostic_setting.key_vault[0].enabled_log : log.category]) == toset(["AuditEvent", "AzurePolicyEvaluationDetails"]) &&
      alltrue([for metric in azurerm_monitor_diagnostic_setting.key_vault[0].enabled_metric : metric.category == "AllMetrics"])
    )
    error_message = "Key Vault diagnostics must target the vault, use the supported discovered categories and the existing workspace."
  }
}

run "key_vault_diagnostics_default_off_preserves_existing_behavior" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/security"
  }
  variables {
    enable_diagnostics = false
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.key_vault) == 0
    error_message = "No Key Vault diagnostic setting may be created when the feature is disabled."
  }
}

run "key_vault_diagnostics_require_a_workspace" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/security"
  }
  variables {
    log_analytics_id = ""
  }
  expect_failures = [azurerm_monitor_diagnostic_setting.key_vault]
}
