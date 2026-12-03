mock_provider "azurerm" {
  mock_resource "azurerm_monitor_action_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Insights/actionGroups/platform"
    }
  }
}

variables {
  subscription_id     = "00000000-0000-0000-0000-000000000001"
  resource_group_name = "test"
  tags = {
    Owner       = "test-owner"
    Department  = "test"
    CostCode    = "test"
    Description = "offline platform alerts test"
  }
}

run "enabled_alerts_use_scoped_signals_and_owned_destination" {
  command = apply
  variables {
    enable_platform_alerts         = true
    platform_alert_email_receivers = ["alerts@example.test"]
  }
  assert {
    condition = (
      azurerm_monitor_action_group.platform[0].enabled &&
      azurerm_monitor_action_group.platform[0].location == "global" &&
      length(azurerm_monitor_action_group.platform[0].email_receiver) == 1 &&
      alltrue([for receiver in azurerm_monitor_action_group.platform[0].email_receiver :
        receiver.email_address == "alerts@example.test" && receiver.use_common_alert_schema
      ])
    )
    error_message = "Alerts must route to the explicit mailbox using the common alert schema."
  }
  assert {
    condition = (
      toset(azurerm_monitor_activity_log_alert.service_health[0].scopes) == toset(["/subscriptions/00000000-0000-0000-0000-000000000001"]) &&
      azurerm_monitor_activity_log_alert.service_health[0].criteria[0].category == "ServiceHealth" &&
      toset(azurerm_monitor_activity_log_alert.service_health[0].criteria[0].service_health[0].events) == toset(["Incident", "Security", "ActionRequired", "Maintenance"])
    )
    error_message = "Service Health requires subscription scope to include global/failover-region events."
  }
  assert {
    condition = (
      toset(azurerm_monitor_activity_log_alert.resource_health[0].scopes) == toset(["/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test"]) &&
      azurerm_monitor_activity_log_alert.resource_health[0].criteria[0].category == "ResourceHealth" &&
      toset(azurerm_monitor_activity_log_alert.resource_health[0].criteria[0].resource_health[0].current) == toset(["Degraded", "Unavailable"]) &&
      toset(azurerm_monitor_activity_log_alert.resource_health[0].criteria[0].resource_health[0].reason) == toset(["PlatformInitiated", "Unknown"]) &&
      toset(azurerm_monitor_activity_log_alert.failed_administration[0].scopes) == toset(azurerm_monitor_activity_log_alert.resource_health[0].scopes) &&
      azurerm_monitor_activity_log_alert.failed_administration[0].criteria[0].category == "Administrative" &&
      azurerm_monitor_activity_log_alert.failed_administration[0].criteria[0].status == "Failed"
    )
    error_message = "Health and failed administrative signals must remain scoped to this landing-zone resource group."
  }
  assert {
    condition = alltrue([for alert in [
      azurerm_monitor_activity_log_alert.service_health[0],
      azurerm_monitor_activity_log_alert.resource_health[0],
      azurerm_monitor_activity_log_alert.failed_administration[0]
      ] : alert.enabled && alert.location == "global" &&
      alltrue([for action in alert.action : action.action_group_id == azurerm_monitor_action_group.platform[0].id])
    ])
    error_message = "Every enabled rule must route to the platform action group and use the supported global alert location."
  }
}

run "default_opt_out_preserves_existing_behavior" {
  command = plan
  assert {
    condition = (
      length(azurerm_monitor_action_group.platform) == 0 &&
      length(azurerm_monitor_activity_log_alert.service_health) == 0 &&
      length(azurerm_monitor_activity_log_alert.resource_health) == 0 &&
      length(azurerm_monitor_activity_log_alert.failed_administration) == 0
    )
    error_message = "The default must not create alert resources outside explicitly enabled environments."
  }
}

run "enabled_alerts_reject_missing_receivers" {
  command = plan
  variables {
    enable_platform_alerts = true
  }
  expect_failures = [var.platform_alert_email_receivers]
}

run "malformed_receivers_fail_explicitly" {
  command = plan
  variables {
    enable_platform_alerts         = true
    platform_alert_email_receivers = ["not-an-email"]
  }
  expect_failures = [var.platform_alert_email_receivers]
}
