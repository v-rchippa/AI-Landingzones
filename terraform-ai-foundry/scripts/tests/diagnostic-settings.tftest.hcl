run "preserve_explicit_service_default" {
  command = plan
  variables {
    diagnostic_settings = {
      existing = {
        log_analytics_destination_type = null
        workspace_resource_id          = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
      }
    }
  }
  assert {
    condition     = var.diagnostic_settings.existing.log_analytics_destination_type == null
    error_message = "The nested module must not replace the landing zone's null destination with Dedicated."
  }
}

run "omitted_destination_uses_service_default" {
  command = plan
  variables {
    diagnostic_settings = {
      existing = {
        workspace_resource_id = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
      }
    }
  }
  assert {
    condition     = var.diagnostic_settings.existing.log_analytics_destination_type == null
    error_message = "Omitted destination must retain the service default."
  }
}

run "explicit_destinations_preserved" {
  command = plan
  variables {
    diagnostic_settings = {
      dedicated = {
        log_analytics_destination_type = "Dedicated"
        workspace_resource_id          = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
      }
      legacy = {
        log_analytics_destination_type = "AzureDiagnostics"
        workspace_resource_id          = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
      }
    }
  }
  assert {
    condition = (
      var.diagnostic_settings.dedicated.log_analytics_destination_type == "Dedicated" &&
      var.diagnostic_settings.legacy.log_analytics_destination_type == "AzureDiagnostics"
    )
    error_message = "Explicit supported destinations must be preserved."
  }
}

run "invalid_destination_rejected" {
  command = plan
  variables {
    diagnostic_settings = {
      invalid = {
        log_analytics_destination_type = "Invalid"
        workspace_resource_id          = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
      }
    }
  }
  expect_failures = [var.diagnostic_settings]
}
