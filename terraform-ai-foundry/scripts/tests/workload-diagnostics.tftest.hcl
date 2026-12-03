mock_provider "azurerm" {
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_types = ["AuditEvent"]
      metrics            = ["AllMetrics"]
    }
  }
  mock_resource "azurerm_monitor_diagnostic_setting" {
    defaults = {
      enabled_metric                 = []
      log_analytics_destination_type = "Dedicated"
    }
  }
}

mock_provider "azurerm" {
  alias = "service_default"
  mock_data "azurerm_monitor_diagnostic_categories" {
    defaults = {
      log_category_types = ["AuditEvent"]
      metrics            = ["AllMetrics"]
    }
  }
  mock_resource "azurerm_monitor_diagnostic_setting" {
    defaults = {
      enabled_metric                 = []
      log_analytics_destination_type = "AzureDiagnostics"
    }
  }
}

variables {
  subscription_id        = "00000000-0000-0000-0000-000000000001"
  resource_group_name    = "test"
  environment            = "dev"
  ai_search_name         = "search-test"
  key_vault_name         = "kv-test"
  cosmos_db_name         = "cosmos-test"
  storage_account_name   = "stdiagnostictest"
  enable_ai_search       = true
  enable_key_vault       = true
  enable_cosmos_db       = true
  enable_storage_account = true
}

run "all_supported_targets_use_the_existing_workspace" {
  command = apply
  variables {
    enable_workload_diagnostics = true
  }
  override_data {
    target = data.azurerm_monitor_diagnostic_categories.workload["cosmos_db"]
    values = {
      log_category_types = ["DataPlaneRequests"]
      metrics            = []
    }
  }
  assert {
    condition = toset(keys(azurerm_monitor_diagnostic_setting.workload)) == toset([
      "search", "key_vault", "cosmos_db", "storage_blob", "storage_file", "storage_queue", "storage_table"
    ])
    error_message = "All seven supported workload service targets must have diagnostics."
  }
  assert {
    condition = alltrue([for key, setting in azurerm_monitor_diagnostic_setting.workload :
      setting.target_resource_id == local.workload_diagnostic_targets[key] &&
      setting.log_analytics_workspace_id == module.ai_foundry_landing_zone.log_analytics_workspace_id &&
      setting.log_analytics_destination_type == "Dedicated" &&
      toset([for log in setting.enabled_log : log.category]) == toset(data.azurerm_monitor_diagnostic_categories.workload[key].log_category_types) &&
      length(setting.enabled_metric) == length(data.azurerm_monitor_diagnostic_categories.workload[key].metrics) &&
      alltrue([for metric in setting.enabled_metric : contains(data.azurerm_monitor_diagnostic_categories.workload[key].metrics, metric.category)])
    ])
    error_message = "Each target must use its supported categories, including services with no metric categories."
  }
}

run "opt_out_preserves_existing_behavior" {
  command = plan
  variables {
    enable_workload_diagnostics = false
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.workload) == 0 && length(data.azurerm_monitor_diagnostic_categories.workload) == 0
    error_message = "Opt-out must not create diagnostics or query categories."
  }
}

run "service_destination_is_not_forced_to_dedicated" {
  command   = apply
  state_key = "service-default"
  providers = {
    azurerm = azurerm.service_default
  }
  variables {
    enable_workload_diagnostics = true
  }
  assert {
    condition = (
      length(azurerm_monitor_diagnostic_setting.workload) == 7 &&
      alltrue([
        for key, setting in azurerm_monitor_diagnostic_setting.workload :
        setting.log_analytics_destination_type == "AzureDiagnostics" &&
        setting.target_resource_id == local.workload_diagnostic_targets[key] &&
        setting.log_analytics_workspace_id == module.ai_foundry_landing_zone.log_analytics_workspace_id &&
        length(setting.enabled_log) > 0
      ])
    )
    error_message = "Retain the provider/API destination instead of forcing Dedicated or disabling diagnostic coverage."
  }
}

run "disabled_services_have_no_targets" {
  command = plan
  variables {
    enable_workload_diagnostics = true
    enable_ai_search            = false
    enable_key_vault            = false
    enable_cosmos_db            = false
    enable_storage_account      = false
  }
  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.workload) == 0
    error_message = "Disabled optional services must never produce diagnostic targets."
  }
}

run "empty_category_response_fails_explicitly" {
  command = plan
  variables {
    enable_workload_diagnostics = true
  }
  override_data {
    target = data.azurerm_monitor_diagnostic_categories.workload["storage_file"]
    values = {
      log_category_types = []
      metrics            = []
    }
  }
  expect_failures = [azurerm_monitor_diagnostic_setting.workload["storage_file"]]
}
