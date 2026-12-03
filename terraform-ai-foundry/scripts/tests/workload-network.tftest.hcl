mock_provider "azurerm" {
  mock_resource "azurerm_subnet" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/workload"
    }
  }
  mock_resource "azurerm_network_security_group" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/networkSecurityGroups/workload"
    }
  }
}

run "dev_workload_network" {
  command = plan

  assert {
    condition = (
      var.jump_vm == null &&
      azurerm_subnet.workload[0].name == "wu3-ai-foundry-workload-dev-net" &&
      azurerm_subnet.workload[0].virtual_network_name == "wu3-vnet-ai-foundry-dev" &&
      azurerm_subnet.workload[0].address_prefixes == tolist(["10.63.98.32/27"]) &&
      length(azurerm_subnet.workload[0].delegation) == 0 &&
      !azurerm_subnet.workload[0].default_outbound_access_enabled &&
      cidrhost(var.workload_subnet.address_prefix, 4) == "10.63.98.36" &&
      cidrhost(var.workload_subnet.address_prefix, -2) == "10.63.98.62" &&
      pow(2, 32 - tonumber(split("/", var.workload_subnet.address_prefix)[1])) - 5 == 27
    )
    error_message = "Dev needs a separate private, nondelegated /27 with 27 assignable IPs, without enabling the jump VM."
  }

  assert {
    condition = (
      azurerm_network_security_group.workload[0].name == "wu3fnddev-nsg-workload-dev" &&
      length(azurerm_subnet_network_security_group_association.workload) == 1 &&
      length(azurerm_network_security_group.workload[0].security_rule) == 2 &&
      toset([for rule in azurerm_network_security_group.workload[0].security_rule : rule.direction]) == toset(["Inbound", "Outbound"]) &&
      alltrue([
        for rule in azurerm_network_security_group.workload[0].security_rule :
        rule.access == "Deny" && rule.priority == 4096 && rule.protocol == "*" &&
        rule.source_port_range == "*" && rule.destination_port_range == "*" &&
        rule.source_address_prefix == "*" && rule.destination_address_prefix == "*"
      ])
    )
    error_message = "The workload subnet requires its own NSG with only explicit inbound/outbound deny rules."
  }
}

run "association_and_handoff" {
  command = apply

  assert {
    condition = (
      azurerm_subnet_network_security_group_association.workload[0].subnet_id == azurerm_subnet.workload[0].id &&
      azurerm_subnet_network_security_group_association.workload[0].network_security_group_id == azurerm_network_security_group.workload[0].id &&
      output.workload_network.subnet_id == azurerm_subnet.workload[0].id &&
      output.workload_network.network_security_group_id == azurerm_network_security_group.workload[0].id
    )
    error_message = "Associate the dedicated NSG and expose the same resource IDs to the customer VM IaC."
  }
}

run "disabled_network" {
  command = plan
  variables {
    workload_subnet = null
  }
  assert {
    condition = (
      length(azurerm_subnet.workload) == 0 &&
      length(azurerm_network_security_group.workload) == 0 &&
      length(azurerm_subnet_network_security_group_association.workload) == 0 &&
      output.workload_network == null
    )
    error_message = "Null must disable every workload network resource and its handoff."
  }
}

run "future_jump_host_can_coexist" {
  command = plan
  variables {
    jump_vm = {
      name                  = "wu3-ai-foundry-jump-dev"
      subnet_name           = "wu3-ai-foundry-jump-dev-net"
      subnet_address_prefix = "10.63.98.0/27"
    }
  }
}

run "reject_reserved_jump_range_while_disabled" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.98.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_larger_range_covering_jump_reservation" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.98.0/26"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "larger_nonoverlapping_allocation_supported" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.98.64/26"
    }
  }
}

run "reject_agent_overlap" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.64.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_private_endpoint_overlap" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.80.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_p3_ingestion_overlap" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.96.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_p3_processing_overlap" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.97.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_outside_vnet" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "192.168.10.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_host_bits" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.98.33/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_ipv6" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "fd00::/64"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_undersized_subnet" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.63.98.32/28"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_duplicate_subnet_name" {
  command = plan
  variables {
    workload_subnet = {
      name           = "WU3-AI-FOUNDRY-PE-DEV-NET"
      address_prefix = "10.63.98.32/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_reserved_jump_name" {
  command = plan
  variables {
    workload_subnet = {
      name           = "wu3-ai-foundry-jump-dev-net"
      address_prefix = "10.63.98.32/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_configured_jump_overlap" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.98.32/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_invalid_name" {
  command = plan
  variables {
    workload_subnet = {
      name           = "invalid-name-"
      address_prefix = "10.63.98.32/27"
    }
  }
  expect_failures = [var.workload_subnet]
}

run "reject_null_prefix" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = null
    }
  }
  expect_failures = [var.workload_subnet]
}
