mock_provider "azurerm" {
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_types = ["ConnectionEvents"]
      metrics            = ["AllMetrics"]
    }
  }
  mock_resource "azurerm_monitor_diagnostic_setting" {
    defaults = {
      enabled_metric = []
    }
  }
}
mock_provider "azapi" {
  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Cache/redisEnterprise/redistest"
      output = {
        properties = {
          hostName = "redistest.westus3.redis.azure.net"
          port     = 10000
        }
      }
    }
  }
  mock_resource "azapi_resource_action" {
    defaults = {
      output = {
        primaryKey = "dGVzdA=="
      }
    }
  }
}

variables {
  name                 = "redistest"
  location             = "westus3"
  resource_group_name  = "test"
  subscription_id      = "00000000-0000-0000-0000-000000000001"
  tags                 = {}
  use_private_endpoint = false
  subnet_id            = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
  dns_zone_id          = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/dns/providers/Microsoft.Network/privateDnsZones/privatelink.redis.azure.net"
  log_analytics_id     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
  enable_diagnostics   = true
}

run "redis_diagnostics_cover_cluster_and_database_scopes" {
  command = apply
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/redis"
  }
  assert {
    condition = (
      toset(keys(azurerm_monitor_diagnostic_setting.redis)) == toset(["cluster", "database"]) &&
      alltrue([for key, setting in azurerm_monitor_diagnostic_setting.redis :
        setting.log_analytics_workspace_id == var.log_analytics_id &&
        toset([for log in setting.enabled_log : log.category]) == toset(["ConnectionEvents"]) &&
        alltrue([for metric in setting.enabled_metric : metric.category == "AllMetrics"])
      ])
    )
    error_message = "Redis diagnostics must cover both the cluster and database scopes with the discovered categories and the existing workspace."
  }
}

run "redis_diagnostics_default_off_preserves_existing_behavior" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/redis"
  }
  variables {
    enable_diagnostics = false
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.redis) == 0
    error_message = "No Redis diagnostic setting may be created when the feature is disabled."
  }
}
