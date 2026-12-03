variable "enable_platform_alerts" {
  description = "Create baseline Service Health, Resource Health and failed administrative-operation alerts. Does not define workload SLOs."
  type        = bool
  default     = false
  nullable    = false
}

variable "platform_alert_email_receivers" {
  description = "Initial platform notification mailboxes. Delivery, operational ownership and escalation require acceptance after deployment."
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition = (!var.enable_platform_alerts || length(var.platform_alert_email_receivers) > 0) && alltrue([
      for email in var.platform_alert_email_receivers : can(regex("^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$", email))
    ])
    error_message = "Enabled platform alerts require at least one valid notification email address."
  }
}

resource "azurerm_monitor_action_group" "platform" {
  count               = var.enable_platform_alerts ? 1 : 0
  name                = "${var.resource_group_name}-platform-alerts"
  resource_group_name = var.resource_group_name
  location            = "global"
  short_name          = "AIPlatform"
  enabled             = true
  tags                = local.tags
  depends_on          = [module.ai_foundry_landing_zone]

  dynamic "email_receiver" {
    for_each = var.platform_alert_email_receivers
    content {
      name                    = "email-${substr(sha256(email_receiver.value), 0, 8)}"
      email_address           = email_receiver.value
      use_common_alert_schema = true
    }
  }
}

resource "azurerm_monitor_activity_log_alert" "service_health" {
  count               = var.enable_platform_alerts ? 1 : 0
  name                = "${var.resource_group_name}-service-health"
  resource_group_name = var.resource_group_name
  location            = "global"
  scopes              = ["/subscriptions/${var.subscription_id}"]
  description         = "Subscription-wide Azure Service Health events, including global and failover regions. Not a workload availability SLO."
  enabled             = true
  tags                = local.tags

  criteria {
    category = "ServiceHealth"
    service_health {
      events = ["Incident", "Security", "ActionRequired", "Maintenance"]
    }
  }
  action {
    action_group_id = azurerm_monitor_action_group.platform[0].id
  }
}

resource "azurerm_monitor_activity_log_alert" "resource_health" {
  count               = var.enable_platform_alerts ? 1 : 0
  name                = "${var.resource_group_name}-resource-health"
  resource_group_name = var.resource_group_name
  location            = "global"
  scopes              = ["/subscriptions/${var.subscription_id}/resourceGroups/${var.resource_group_name}"]
  description         = "Degraded or unavailable resources reporting Azure Resource Health, excluding explicitly user-initiated transitions."
  enabled             = true
  tags                = local.tags

  criteria {
    category = "ResourceHealth"
    resource_health {
      current = ["Degraded", "Unavailable"]
      reason  = ["PlatformInitiated", "Unknown"]
    }
  }
  action {
    action_group_id = azurerm_monitor_action_group.platform[0].id
  }
}

resource "azurerm_monitor_activity_log_alert" "failed_administration" {
  count               = var.enable_platform_alerts ? 1 : 0
  name                = "${var.resource_group_name}-failed-administration"
  resource_group_name = var.resource_group_name
  location            = "global"
  scopes              = ["/subscriptions/${var.subscription_id}/resourceGroups/${var.resource_group_name}"]
  description         = "Failed ARM administrative operations within the landing-zone resource group. Does not monitor application/data-plane errors."
  enabled             = true
  tags                = local.tags

  criteria {
    category = "Administrative"
    status   = "Failed"
  }
  action {
    action_group_id = azurerm_monitor_action_group.platform[0].id
  }
}
