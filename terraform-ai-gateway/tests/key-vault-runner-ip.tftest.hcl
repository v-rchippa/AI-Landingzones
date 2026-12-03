mock_provider "azurerm" {
  mock_resource "azurerm_key_vault" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.KeyVault/vaults/kvtest"
    }
  }
  mock_resource "azurerm_private_endpoint" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateEndpoints/test"
    }
  }
}
mock_provider "time" {}
mock_provider "null" {}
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
  enable_diagnostics            = false
}

# Production and any private-runner environment keep auto-detect off: no public
# firewall change is made by Terraform.
run "runner_ip_step_absent_by_default" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/security"
  }
  assert {
    condition     = length(null_resource.readd_runner_ip) == 0
    error_message = "The runner IP re-allow step must not exist unless readd_runner_ip_after_acl_update is true."
  }
}

# Dev and QA use GitHub-hosted runners and enable auto-detect.
run "runner_ip_step_present_when_enabled" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/security"
  }
  variables {
    readd_runner_ip_after_acl_update = true
  }
  assert {
    condition     = length(null_resource.readd_runner_ip) == 1
    error_message = "The runner IP re-allow step must exist when readd_runner_ip_after_acl_update is true."
  }
}
