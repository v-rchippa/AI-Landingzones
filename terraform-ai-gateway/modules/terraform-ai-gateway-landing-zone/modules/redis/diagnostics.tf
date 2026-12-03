locals {
  # Cluster scope exposes metrics; the database scope exposes connection-event logs.
  diagnostic_targets = var.enable_diagnostics ? {
    cluster  = azapi_resource.redis.id
    database = azapi_resource.redis_db.id
  } : {}
}

data "azurerm_monitor_diagnostic_categories" "redis" {
  for_each    = local.diagnostic_targets
  resource_id = each.value
}

resource "azurerm_monitor_diagnostic_setting" "redis" {
  for_each = local.diagnostic_targets

  name                           = "diag-redis-${each.key}-${var.name}"
  target_resource_id             = each.value
  log_analytics_workspace_id     = var.log_analytics_id
  log_analytics_destination_type = "Dedicated"

  lifecycle {
    precondition {
      condition     = trimspace(var.log_analytics_id) != ""
      error_message = "Redis diagnostics require the existing workload workspace resource ID."
    }
    precondition {
      condition     = length(data.azurerm_monitor_diagnostic_categories.redis[each.key].log_category_types) + length(data.azurerm_monitor_diagnostic_categories.redis[each.key].metrics) > 0
      error_message = "The Redis scope returned no supported diagnostic categories; review applicability instead of creating an empty setting."
    }
  }

  dynamic "enabled_log" {
    for_each = data.azurerm_monitor_diagnostic_categories.redis[each.key].log_category_types
    content {
      category = enabled_log.value
    }
  }
  dynamic "enabled_metric" {
    for_each = data.azurerm_monitor_diagnostic_categories.redis[each.key].metrics
    content {
      category = enabled_metric.value
    }
  }
}
