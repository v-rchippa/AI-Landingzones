mock_provider "azurerm" {
  mock_resource "azurerm_cosmosdb_account" {
    defaults = {
      id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.DocumentDB/databaseAccounts/test-cosmos"
    }
  }
  mock_resource "azurerm_log_analytics_workspace" {
    defaults = {
      id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test-law"
    }
  }
}
run "cosmos_dev_defaults_preserved" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/cosmosdb"
  }
  variables {
    resource_group_name           = "test"
    location                      = "westus3"
    tags                          = {}
    account_name                  = "test-cosmos"
    throughput_rus                = 1000
    public_network_access         = "Disabled"
    subnet_id                     = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
    vnet_id                       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
    dns_zone_id                   = ""
    managed_identity_principal_id = "22222222-2222-2222-2222-222222222222"
    log_analytics_id              = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test-law"
  }
  assert {
    condition = (
      one(azurerm_cosmosdb_account.citadel.capabilities).name == "EnableServerless" &&
      azurerm_cosmosdb_account.citadel.backup[0].storage_redundancy == "Local"
    )
    error_message = "Dev defaults must remain serverless with Local backups."
  }
}

run "cosmos_qa_provisioned_geo_baseline" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/cosmosdb"
  }
  variables {
    resource_group_name           = "test"
    location                      = "westus3"
    tags                          = {}
    account_name                  = "test-cosmos"
    throughput_rus                = 1000
    enable_serverless             = false
    backup_storage_redundancy     = "Geo"
    public_network_access         = "Disabled"
    subnet_id                     = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
    vnet_id                       = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
    dns_zone_id                   = ""
    managed_identity_principal_id = "22222222-2222-2222-2222-222222222222"
    log_analytics_id              = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test-law"
  }
  assert {
    condition = (
      length(azurerm_cosmosdb_account.citadel.capabilities) == 0 &&
      azurerm_cosmosdb_account.citadel.backup[0].storage_redundancy == "Geo" &&
      azurerm_cosmosdb_sql_database.usage.throughput == 1000 &&
      !azurerm_cosmosdb_account.citadel.public_network_access_enabled
    )
    error_message = "QA must actually plan provisioned 1000 RU/s and Geo backups, not merely accept those inputs."
  }
}
