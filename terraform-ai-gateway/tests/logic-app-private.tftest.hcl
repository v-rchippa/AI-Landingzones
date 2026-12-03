mock_provider "azurerm" {
  mock_resource "azurerm_storage_account" {
    defaults = {
      id                 = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Storage/storageAccounts/stlogictest"
      primary_access_key = "dGVzdA=="
    }
  }
  mock_resource "azurerm_service_plan" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Web/serverFarms/test"
    }
  }
  mock_resource "azurerm_logic_app_standard" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Web/sites/test"
    }
  }
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_types = ["StorageRead", "StorageWrite", "StorageDelete"]
      metrics            = ["Transaction"]
    }
  }
  mock_resource "azurerm_monitor_diagnostic_setting" {
    defaults = {
      enabled_metric = []
    }
  }
}
mock_provider "azapi" {}
mock_provider "archive" {}
mock_provider "null" {}
mock_provider "time" {}

variables {
  subscription_id                    = "00000000-0000-0000-0000-000000000001"
  resource_group_name                = "test"
  location                           = "westus3"
  tags                               = {}
  environment_name                   = "dev"
  random_suffix                      = "test01"
  name                               = "test"
  storage_account_name               = "stlogictest"
  sku_tier                           = "WorkflowStandard"
  sku_size                           = "WS1"
  subnet_id                          = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/integration"
  pe_subnet_id                       = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
  eventhub_endpoint_host             = "test.servicebus.windows.net"
  cosmos_db_endpoint                 = "https://test.documents.azure.com:443/"
  app_insights_connection_string     = ""
  managed_identity_id                = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test"
  managed_identity_client_id         = "00000000-0000-0000-0000-000000000002"
  managed_identity_principal_id      = "00000000-0000-0000-0000-000000000003"
  log_analytics_id                   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
  dns_zone_id_blob                   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net"
  dns_zone_id_file                   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.file.core.windows.net"
  dns_zone_id_queue                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.queue.core.windows.net"
  dns_zone_id_table                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.table.core.windows.net"
  dns_zone_id_site                   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.azurewebsites.net"
  enable_code_deploy                 = false
  create_azuremonitor_api_connection = false
  enable_cosmos_role_assignment      = false
  enable_private_endpoint            = true
  enable_storage_diagnostics         = true
}

run "stage_private_endpoint_and_all_storage_diagnostics" {
  command = apply
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/logic-app"
  }
  assert {
    condition = (
      length(azurerm_private_endpoint.site) == 1 &&
      azurerm_private_endpoint.site[0].subnet_id == var.pe_subnet_id &&
      toset(azurerm_private_endpoint.site[0].private_service_connection[0].subresource_names) == toset(["sites"]) &&
      azurerm_private_endpoint.site[0].private_dns_zone_group[0].private_dns_zone_ids == tolist([var.dns_zone_id_site]) &&
      azurerm_logic_app_standard.usage_ingestion.virtual_network_subnet_id == var.subnet_id &&
      azurerm_logic_app_standard.usage_ingestion.public_network_access == "Enabled" &&
      azurerm_storage_account.logic_app.public_network_access_enabled &&
      azurerm_logic_app_standard.usage_ingestion.https_only == true
    )
    error_message = "Staging must add private inbound sites access without losing outbound integration or prematurely disabling public deployment access; HTTPS-only must be enforced."
  }
  assert {
    condition     = azurerm_logic_app_standard.usage_ingestion.app_settings["FUNCTIONS_WORKER_RUNTIME"] == "dotnet"
    error_message = "Standard Logic Apps require the dotnet worker; Terraform must not revert it to node."
  }
  assert {
    condition = (
      toset(keys(azurerm_monitor_diagnostic_setting.storage)) == toset(["blob", "file", "queue", "table"]) &&
      alltrue([for key, setting in azurerm_monitor_diagnostic_setting.storage :
        setting.target_resource_id == "${azurerm_storage_account.logic_app.id}/${key}Services/default" &&
        setting.log_analytics_workspace_id == var.log_analytics_id &&
        toset([for log in setting.enabled_log : log.category]) == toset(["StorageRead", "StorageWrite", "StorageDelete"]) &&
        length(setting.enabled_metric) == 1 &&
        alltrue([for metric in setting.enabled_metric : metric.category == "Transaction"])
      ])
    )
    error_message = "All four supported storage services must use their exact service scope, supported categories and existing workspace."
  }
}

run "verified_private_only_cutover" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/logic-app"
  }
  variables {
    site_public_network_access_enabled = false
    private_access_verified            = true
    public_network_access_enabled      = false
  }
  assert {
    condition = (
      azurerm_logic_app_standard.usage_ingestion.public_network_access == "Disabled" &&
      !azurerm_storage_account.logic_app.public_network_access_enabled
    )
    error_message = "Verified private cutover must disable public site and runtime-storage access."
  }
}

run "reject_unverified_cutover" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/logic-app"
  }
  variables {
    site_public_network_access_enabled = false
  }
  expect_failures = [azurerm_logic_app_standard.usage_ingestion]
}

run "reject_incorrect_dns_zone" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/logic-app"
  }
  variables {
    dns_zone_id_site = ""
  }
  expect_failures = [azurerm_private_endpoint.site]
}

run "reject_shared_integration_endpoint_subnet" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/logic-app"
  }
  variables {
    pe_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/integration"
  }
  expect_failures = [azurerm_private_endpoint.site]
}

run "opt_out_preserves_existing_resources" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/logic-app"
  }
  variables {
    enable_private_endpoint    = false
    enable_storage_diagnostics = false
  }
  assert {
    condition = (
      length(azurerm_private_endpoint.site) == 0 &&
      length(azurerm_monitor_diagnostic_setting.storage) == 0 &&
      length(azurerm_private_endpoint.storage_blob) == 1 &&
      length(azurerm_private_endpoint.storage_file) == 1 &&
      length(azurerm_private_endpoint.storage_table) == 1 &&
      length(azurerm_private_endpoint.storage_queue) == 1
    )
    error_message = "Opt-out must preserve existing storage endpoints without new site or diagnostic resources."
  }
}
