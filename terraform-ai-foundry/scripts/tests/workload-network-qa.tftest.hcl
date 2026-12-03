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

run "qa_workload_network" {
  command = plan

  assert {
    condition = (
      var.environment == "qa" &&
      var.jump_vm == null &&
      azurerm_subnet.workload[0].name == "wu3-ai-foundry-workload-qa-net" &&
      azurerm_subnet.workload[0].virtual_network_name == "wu3-vnet-ai-foundry-qa" &&
      azurerm_subnet.workload[0].address_prefixes == tolist(["10.64.98.32/27"]) &&
      length(azurerm_subnet.workload[0].delegation) == 0 &&
      !azurerm_subnet.workload[0].default_outbound_access_enabled &&
      cidrhost(var.workload_subnet.address_prefix, 4) == "10.64.98.36" &&
      cidrhost(var.workload_subnet.address_prefix, -2) == "10.64.98.62" &&
      pow(2, 32 - tonumber(split("/", var.workload_subnet.address_prefix)[1])) - 5 == 27
    )
    error_message = "QA needs the same separate private, nondelegated /27 as Dev, with 27 assignable IPs, without enabling the jump VM."
  }

  assert {
    condition = (
      azurerm_network_security_group.workload[0].name == "wu3fndqa-nsg-workload-qa" &&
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
    error_message = "The QA workload subnet requires its own NSG with only explicit inbound/outbound deny rules."
  }
}

run "qa_association_and_handoff" {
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

run "qa_reject_overlap_with_agent_or_endpoint_subnets" {
  command = plan
  variables {
    workload_subnet = {
      name           = "workload-net"
      address_prefix = "10.64.80.0/27"
    }
  }
  expect_failures = [var.workload_subnet]
}
