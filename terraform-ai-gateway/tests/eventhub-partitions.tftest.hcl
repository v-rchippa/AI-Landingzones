mock_provider "azurerm" {
  mock_resource "azurerm_eventhub_namespace" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.EventHub/namespaces/test-events"
    }
  }
}
mock_provider "azapi" {}

variables {
  resource_group_name         = "test"
  location                    = "westus3"
  tags                        = {}
  namespace_name              = "test-events"
  capacity_units              = 2
  partition_count             = 4
  public_network_access       = "Disabled"
  subnet_id                   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
  vnet_id                     = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
  dns_zone_id                 = ""
  apim_identity_principal_id  = "00000000-0000-0000-0000-000000000002"
  usage_identity_principal_id = "00000000-0000-0000-0000-000000000003"
}

run "preserve_existing_partition_counts" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/eventhub"
  }
  assert {
    condition = (
      azurerm_eventhub.ai_usage.partition_count == 4 &&
      azurerm_eventhub.pii_usage.partition_count == 2
    )
    error_message = "Existing environments must retain 4 ai-usage and 2 pii-usage partitions."
  }
}

run "partition_input_controls_ai_usage_only" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/eventhub"
  }
  variables {
    partition_count = 8
  }
  assert {
    condition = (
      azurerm_eventhub.ai_usage.partition_count == 8 &&
      azurerm_eventhub.pii_usage.partition_count == 2
    )
    error_message = "The partition input must affect the actual ai-usage resource without changing pii-usage."
  }
}

run "reject_fractional_partitions" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/eventhub"
  }
  variables {
    partition_count = 4.5
  }
  expect_failures = [var.partition_count]
}

run "reject_excessive_standard_partitions" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/eventhub"
  }
  variables {
    partition_count = 33
  }
  expect_failures = [var.partition_count]
}
