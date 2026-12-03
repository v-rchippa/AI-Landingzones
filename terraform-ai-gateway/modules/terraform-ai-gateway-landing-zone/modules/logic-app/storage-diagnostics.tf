locals {
  storage_diagnostic_services = var.enable_storage_diagnostics ? toset(["blob", "file", "queue", "table"]) : toset([])
}

data "azurerm_monitor_diagnostic_categories" "storage" {
  for_each    = local.storage_diagnostic_services
  resource_id = "${azurerm_storage_account.logic_app.id}/${each.key}Services/default"
}

resource "azurerm_monitor_diagnostic_setting" "storage" {
  for_each = local.storage_diagnostic_services

  name                           = "diag-storage-${each.key}-${var.environment_name}"
  target_resource_id             = data.azurerm_monitor_diagnostic_categories.storage[each.key].resource_id
  log_analytics_workspace_id     = var.log_analytics_id
  log_analytics_destination_type = "Dedicated"

  lifecycle {
    precondition {
      condition     = trimspace(var.log_analytics_id) != ""
      error_message = "Storage diagnostics require the existing workload workspace resource ID."
    }
    precondition {
      condition     = length(data.azurerm_monitor_diagnostic_categories.storage[each.key].log_category_types) + length(data.azurerm_monitor_diagnostic_categories.storage[each.key].metrics) > 0
      error_message = "The storage service returned no supported diagnostic categories; review applicability instead of creating an empty setting."
    }
  }

  dynamic "enabled_log" {
    for_each = data.azurerm_monitor_diagnostic_categories.storage[each.key].log_category_types
    content {
      category = enabled_log.value
    }
  }
  dynamic "enabled_metric" {
    for_each = data.azurerm_monitor_diagnostic_categories.storage[each.key].metrics
    content {
      category = enabled_metric.value
    }
  }
}
