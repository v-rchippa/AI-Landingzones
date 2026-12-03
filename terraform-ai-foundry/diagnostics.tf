variable "enable_workload_diagnostics" {
  description = "Send supported Search, Key Vault, Cosmos DB and Blob/File/Queue/Table service diagnostics to the existing workload workspace."
  type        = bool
  default     = false
}

locals {
  diagnostic_resource_prefix = "/subscriptions/${var.subscription_id}/resourceGroups/${var.resource_group_name}/providers"
  workload_diagnostic_targets = var.enable_workload_diagnostics ? merge(
    var.enable_ai_search ? {
      search = "${local.diagnostic_resource_prefix}/Microsoft.Search/searchServices/${var.ai_search_name}"
    } : {},
    var.enable_key_vault ? {
      key_vault = "${local.diagnostic_resource_prefix}/Microsoft.KeyVault/vaults/${var.key_vault_name}"
    } : {},
    var.enable_cosmos_db ? {
      cosmos_db = "${local.diagnostic_resource_prefix}/Microsoft.DocumentDB/databaseAccounts/${var.cosmos_db_name}"
    } : {},
    var.enable_storage_account ? {
      for service in ["blob", "file", "queue", "table"] :
      "storage_${service}" => "${local.diagnostic_resource_prefix}/Microsoft.Storage/storageAccounts/${var.storage_account_name}/${service}Services/default"
    } : {}
  ) : {}
}

data "azurerm_monitor_diagnostic_categories" "workload" {
  for_each    = local.workload_diagnostic_targets
  resource_id = each.value

  depends_on = [module.ai_foundry_landing_zone]
}

resource "azurerm_monitor_diagnostic_setting" "workload" {
  for_each = local.workload_diagnostic_targets

  name                       = "diag-${each.key}-${var.environment}"
  target_resource_id         = each.value
  log_analytics_workspace_id = module.ai_foundry_landing_zone.log_analytics_workspace_id
  # Optional/computed in AzureRM: retain the existing API value; new settings use the service default.
  log_analytics_destination_type = null

  lifecycle {
    precondition {
      condition     = length(data.azurerm_monitor_diagnostic_categories.workload[each.key].log_category_types) + length(data.azurerm_monitor_diagnostic_categories.workload[each.key].metrics) > 0
      error_message = "The workload target returned no supported diagnostic categories; review applicability instead of creating an empty setting."
    }
  }

  dynamic "enabled_log" {
    for_each = data.azurerm_monitor_diagnostic_categories.workload[each.key].log_category_types
    content {
      category = enabled_log.value
    }
  }
  dynamic "enabled_metric" {
    for_each = data.azurerm_monitor_diagnostic_categories.workload[each.key].metrics
    content {
      category = enabled_metric.value
    }
  }
}
