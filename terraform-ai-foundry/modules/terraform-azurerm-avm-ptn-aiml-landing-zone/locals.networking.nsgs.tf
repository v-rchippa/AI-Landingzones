#TODO: Come up with a standard set of NSG rules for the AI ALZ. This is a starting point.
locals {
  # Whether an AppGatewaySubnet is actually being deployed for this landing
  # zone. Using contains(keys(...)) rather than a direct map index avoids
  # Terraform's conditional-expression type-checking from evaluating (and
  # failing on) an invalid index when the subnet is disabled, as happens
  # with a bare `module.ai_lz_vnet[0].subnets["AppGatewaySubnet"]` lookup.
  appgw_subnet_deployed = length(var.vnet_definition.existing_byo_vnet) > 0 ? contains(keys(module.byo_subnets), "AppGatewaySubnet") : contains(keys(module.ai_lz_vnet[0].subnets), "AppGatewaySubnet")
  # Resolved only when the subnet actually exists; try() guards against the
  # same invalid-index failure in the unused side of the ternary above,
  # since Terraform evaluates both branches for type unification.
  appgw_subnet_address_prefixes = local.appgw_subnet_deployed ? (length(var.vnet_definition.existing_byo_vnet) > 0 ? try(module.byo_subnets["AppGatewaySubnet"].address_prefixes, []) : try(module.ai_lz_vnet[0].subnets["AppGatewaySubnet"].address_prefixes, [])) : []
  base_nsg_rules = {
    "rule01" = {
      name                         = "Allow-RFC-1918-Any"
      access                       = "Allow"
      destination_address_prefixes = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
      destination_port_range       = "*"
      direction                    = "Outbound"
      priority                     = 100
      protocol                     = "*"
      source_address_prefixes      = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
      source_port_range            = "*"
    }
    "apim_rule01" = {
      name                       = "Allow-APIM-Management"
      access                     = "Allow"
      destination_address_prefix = "VirtualNetwork"
      destination_port_range     = "3443"
      direction                  = "Inbound"
      priority                   = 130
      protocol                   = "Tcp"
      source_address_prefix      = "ApiManagement"
      source_port_range          = "*"
    }
    "apim_rule02" = {
      name                       = "Allow-APIM-Storage-Outbound"
      access                     = "Allow"
      destination_address_prefix = "Storage"
      destination_port_range     = "443"
      direction                  = "Outbound"
      priority                   = 110
      protocol                   = "Tcp"
      source_address_prefix      = "VirtualNetwork"
      source_port_range          = "*"
    }
    "apim_rule03" = {
      name                       = "Allow-APIM-LoadBalancer"
      access                     = "Allow"
      destination_address_prefix = "VirtualNetwork"
      destination_port_range     = "6390"
      direction                  = "Inbound"
      priority                   = 140
      protocol                   = "Tcp"
      source_address_prefix      = "AzureLoadBalancer"
      source_port_range          = "*"
    }

  }
  # App Gateway NSG rules only make sense (and only produce valid
  # destination_address_prefixes) when an AppGatewaySubnet is actually
  # deployed. Omitted entirely otherwise, rather than included with an
  # empty address list, which the azurerm provider rejects.
  #
  # This uses merge() over a for-expression driven by a conditional list,
  # NOT a plain ternary between this object and {}: the three rules below
  # don't all share the same attribute names (e.g. destination_address_prefix
  # vs destination_address_prefixes), so a `cond ? {...} : {}` ternary fails
  # Terraform's conditional type-unification with "Inconsistent conditional
  # result types" - the true/false branches must have structurally
  # compatible object types, and {} can't satisfy that. Iterating over
  # `local.appgw_subnet_deployed ? [1] : []` instead means the rule object
  # literal is only ever evaluated (and only ever needs to type-check) when
  # the subnet is actually deployed; when the list is empty, merge() just
  # returns {} without evaluating the body at all.
  appgw_nsg_rules = merge([
    for _ in(local.appgw_subnet_deployed ? [1] : []) : {
      "appgw_rule01" = {
        name                       = "Allow-AppGW_Management"
        access                     = "Allow"
        destination_address_prefix = "*" # Allow to all addresses as per MS documentation, https://learn.microsoft.com/en-us/azure/application-gateway/configuration-infrastructure#network-security-groups
        destination_port_range     = "65200-65535"
        direction                  = "Inbound"
        priority                   = 110
        protocol                   = "*"
        source_address_prefix      = "GatewayManager"
        source_port_range          = "*"
      }
      "appgw_rule02" = {
        name                         = "Allow-AppGW_Web"
        access                       = "Allow"
        destination_address_prefixes = local.appgw_subnet_address_prefixes
        destination_port_ranges      = ["80", "443"]
        direction                    = "Inbound"
        priority                     = 120
        protocol                     = "Tcp"
        source_address_prefix        = "*"
        source_port_range            = "*"
      }
      "appgw_rule03" = {
        name                         = "Allow-AppGW_LoadBalancer"
        access                       = "Allow"
        destination_address_prefixes = local.appgw_subnet_address_prefixes
        destination_port_range       = "*"
        direction                    = "Inbound"
        priority                     = 4000
        protocol                     = "*"
        source_address_prefix        = "AzureLoadBalancer"
        source_port_range            = "*"
      }
    }
  ]...)
  nsg_name = try(var.nsgs_definition.name, null) != null ? var.nsgs_definition.name : (var.name_prefix != null ? "${var.name_prefix}-ai-alz-nsg" : "ai-alz-nsg")
  nsg_rules = merge(
    local.base_nsg_rules,
    local.appgw_nsg_rules,
    var.nsgs_definition.security_rules
  )
}
