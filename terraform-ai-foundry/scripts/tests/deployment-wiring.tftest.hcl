mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      tenant_id = "00000000-0000-0000-0000-000000000001"
    }
  }
}
mock_provider "azapi" {}
mock_provider "modtm" {}
mock_provider "random" {}
mock_provider "time" {}

variables {
  key_vault_definition = {
    primary = { name = "test-standard-vault", sku = "standard" }
  }
}

run "standard_sku_without_firewall_ip" {
  command = plan
  assert {
    condition     = module.key_vault["primary"].test_sku == "standard"
    error_message = "The actual Key Vault resource must honor Standard instead of defaulting to Premium."
  }
  assert {
    condition     = length(module.fw_pip) == 0
    error_message = "A disabled firewall must not create an unused public IP."
  }
}

run "premium_sku_with_firewall_ip" {
  command = plan
  variables {
    key_vault_definition = {
      primary = { name = "test-premium-vault", sku = "premium" }
    }
    firewall_definition = { deploy = true }
  }
  assert {
    condition     = module.key_vault["primary"].test_sku == "premium" && length(module.fw_pip) == 1
    error_message = "Explicit Premium and a local firewall must retain their requested SKU and public IP."
  }
}

run "preserve_firewall_ip_and_public_log_analytics" {
  command = plan
  variables {
    firewall_definition = { deploy = false, retain_public_ip = true }
    law_definition = {
      internet_ingestion_enabled = true
      internet_query_enabled     = true
    }
  }
  assert {
    condition     = length(module.fw_pip) == 1
    error_message = "Explicit retention must preserve the public IP with the firewall disabled."
  }
  assert {
    condition     = module.log_analytics_workspace[0].test_public_access.ingestion && module.log_analytics_workspace[0].test_public_access.query
    error_message = "Public ingestion and query settings must reach the actual workspace resource."
  }
}

run "log_analytics_private_by_default" {
  command = plan
  assert {
    condition     = !module.log_analytics_workspace[0].test_public_access.ingestion && !module.log_analytics_workspace[0].test_public_access.query
    error_message = "Production must retain the private workspace access default."
  }
}

run "platform_landing_zone_has_no_firewall_ip" {
  command = plan
  variables {
    flag_platform_landing_zone = true
    firewall_definition        = { deploy = true, retain_public_ip = true }
  }
  assert {
    condition     = length(module.fw_pip) == 0
    error_message = "The platform landing-zone guard must still suppress the local firewall IP."
  }
}

run "byo_vnet_has_no_firewall_ip" {
  command = plan
  variables {
    vnet_definition     = { existing_byo_vnet = { primary = { vnet_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/existing" } } }
    firewall_definition = { deploy = true, retain_public_ip = true }
  }
  assert {
    condition     = length(module.fw_pip) == 0
    error_message = "A BYO VNet must not receive a new local firewall IP."
  }
}
