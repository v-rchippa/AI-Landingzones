data "azurerm_monitor_diagnostic_categories" "key_vault" {
  count       = var.enable_diagnostics ? 1 : 0
  resource_id = azurerm_key_vault.citadel.id
}

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  count                          = var.enable_diagnostics ? 1 : 0
  name                           = "diag-key-vault-${var.key_vault_name}"
  target_resource_id             = azurerm_key_vault.citadel.id
  log_analytics_workspace_id     = var.log_analytics_id
  log_analytics_destination_type = "Dedicated"

  lifecycle {
    precondition {
      condition     = trimspace(var.log_analytics_id) != ""
      error_message = "Key Vault diagnostics require the existing workload workspace resource ID."
    }
    precondition {
      condition     = length(data.azurerm_monitor_diagnostic_categories.key_vault[0].log_category_types) + length(data.azurerm_monitor_diagnostic_categories.key_vault[0].metrics) > 0
      error_message = "The Key Vault returned no supported diagnostic categories; review applicability instead of creating an empty setting."
    }
  }

  dynamic "enabled_log" {
    for_each = data.azurerm_monitor_diagnostic_categories.key_vault[0].log_category_types
    content {
      category = enabled_log.value
    }
  }
  dynamic "enabled_metric" {
    for_each = data.azurerm_monitor_diagnostic_categories.key_vault[0].metrics
    content {
      category = enabled_metric.value
    }
  }
}
