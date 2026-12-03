variable "workload_subnet" {
  description = "Optional nondelegated workload subnet with a dedicated deny-by-default NSG. Null disables creation. Confirm allocation with network/IPAM owners before apply."
  type = object({
    name           = string
    address_prefix = string
  })
  default = null

  validation {
    condition = var.workload_subnet == null ? true : try(
      can(regex("^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$", var.workload_subnet.name)) &&
      can(regex("[A-Za-z0-9_]$", var.workload_subnet.name)) &&
      !contains(concat(
        [lower(var.agent_subnet_name), lower(var.private_endpoint_subnet_name)],
        var.environment == "dev" ? ["wu3-ai-foundry-jump-dev-net"] : [],
        var.jump_vm == null ? [] : [lower(var.jump_vm.subnet_name)],
        var.p3_hosting_subnets == null ? [] : [
          lower(var.p3_hosting_subnets.ingestion.name),
          lower(var.p3_hosting_subnets.processing.name)
        ]
      ), lower(var.workload_subnet.name)), false
    )
    error_message = "Supply a valid workload subnet name distinct from agent, private endpoint, P3 and reserved jump-host subnet names."
  }

  validation {
    condition = var.workload_subnet == null ? true : try(
      can(cidrnetmask(var.workload_subnet.address_prefix)) &&
      cidrhost(var.workload_subnet.address_prefix, 0) == split("/", var.workload_subnet.address_prefix)[0] &&
      tostring(tonumber(split("/", var.workload_subnet.address_prefix)[1])) == split("/", var.workload_subnet.address_prefix)[1] &&
      tonumber(split("/", var.workload_subnet.address_prefix)[1]) <= 27 &&
      tonumber(split("/", var.workload_subnet.address_prefix)[1]) >= tonumber(split("/", var.vnet_address_space)[1]) &&
      cidrhost("${cidrhost(var.workload_subnet.address_prefix, 0)}/${split("/", var.vnet_address_space)[1]}", 0) == cidrhost(var.vnet_address_space, 0), false
    )
    error_message = "The workload subnet must be a canonical IPv4 CIDR, /27 or larger, wholly inside the Foundry VNet."
  }

  validation {
    condition = var.workload_subnet == null ? true : try(alltrue([
      for prefix in concat(
        [var.agent_subnet_address_prefix, var.private_endpoint_subnet_address_prefix],
        var.environment == "dev" ? ["10.63.98.0/27"] : [],
        var.jump_vm == null ? [] : [var.jump_vm.subnet_address_prefix],
        var.p3_hosting_subnets == null ? [] : [
          var.p3_hosting_subnets.ingestion.address_prefix,
          var.p3_hosting_subnets.processing.address_prefix
        ]
      ) :
      cidrhost("${cidrhost(var.workload_subnet.address_prefix, 0)}/${min(tonumber(split("/", var.workload_subnet.address_prefix)[1]), tonumber(split("/", prefix)[1]))}", 0) !=
      cidrhost("${cidrhost(prefix, 0)}/${min(tonumber(split("/", var.workload_subnet.address_prefix)[1]), tonumber(split("/", prefix)[1]))}", 0)
    ]), false)
    error_message = "The workload subnet must not overlap agent, private endpoint, P3, configured jump-host or reserved Dev jump-host (10.63.98.0/27) allocations."
  }
}

resource "azurerm_subnet" "workload" {
  count = var.workload_subnet == null ? 0 : 1

  name                            = var.workload_subnet.name
  resource_group_name             = var.resource_group_name
  virtual_network_name            = var.vnet_name
  address_prefixes                = [var.workload_subnet.address_prefix]
  default_outbound_access_enabled = false

  depends_on = [module.ai_foundry_landing_zone]
}

resource "azurerm_network_security_group" "workload" {
  count = var.workload_subnet == null ? 0 : 1

  name                = "${var.name_prefix}-nsg-workload-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags

  dynamic "security_rule" {
    for_each = toset(["Inbound", "Outbound"])
    content {
      name                       = "Deny-All-${security_rule.value}"
      priority                   = 4096
      direction                  = security_rule.value
      access                     = "Deny"
      protocol                   = "*"
      source_port_range          = "*"
      destination_port_range     = "*"
      source_address_prefix      = "*"
      destination_address_prefix = "*"
    }
  }

  depends_on = [module.ai_foundry_landing_zone]
}

resource "azurerm_subnet_network_security_group_association" "workload" {
  count = var.workload_subnet == null ? 0 : 1

  subnet_id                 = azurerm_subnet.workload[0].id
  network_security_group_id = azurerm_network_security_group.workload[0].id
}

output "workload_network" {
  description = "Non-secret subnet/NSG handoff for customer-managed VMs. Null when disabled. Approved connectivity rules and egress are required before workload use."
  value = var.workload_subnet == null ? null : {
    subnet_id                 = azurerm_subnet.workload[0].id
    subnet_name               = azurerm_subnet.workload[0].name
    address_prefix            = var.workload_subnet.address_prefix
    network_security_group_id = azurerm_network_security_group.workload[0].id
  }
  depends_on = [azurerm_subnet_network_security_group_association.workload]
}
