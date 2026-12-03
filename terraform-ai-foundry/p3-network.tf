variable "p3_hosting_subnets" {
  description = "Optional dedicated P3 hosting pair in the existing Foundry VNet. Supply only IPAM-approved names, IPv4 allocations, and (optionally) approved existing route table IDs. Null disables creation."
  type = object({
    allocation_approved = optional(bool, false)
    ingestion = object({
      name           = string
      address_prefix = string
      route_table_id = optional(string)
    })
    processing = object({
      name           = string
      address_prefix = string
      route_table_id = optional(string)
    })
  })
  default = null

  validation {
    condition     = var.p3_hosting_subnets == null ? true : var.p3_hosting_subnets.allocation_approved
    error_message = "P3 subnet creation requires explicit allocation_approved = true after network/IPAM approval."
  }

  validation {
    condition = var.p3_hosting_subnets == null ? true : (
      alltrue([
        for subnet in [var.p3_hosting_subnets.ingestion, var.p3_hosting_subnets.processing] : try(
          can(regex("^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$", subnet.name)) &&
          can(regex("[A-Za-z0-9_]$", subnet.name)), false
        )
      ]) &&
      lower(var.p3_hosting_subnets.ingestion.name) != lower(var.p3_hosting_subnets.processing.name)
    )
    error_message = "P3 ingestion and processing require distinct, non-null Azure subnet names (1-80 characters, valid start/end)."
  }

  validation {
    condition = var.p3_hosting_subnets == null ? true : alltrue([
      for subnet in [var.p3_hosting_subnets.ingestion, var.p3_hosting_subnets.processing] : try(
        can(cidrnetmask(subnet.address_prefix)) &&
        cidrhost(subnet.address_prefix, 0) == split("/", subnet.address_prefix)[0] &&
        tostring(tonumber(split("/", subnet.address_prefix)[1])) == split("/", subnet.address_prefix)[1] &&
        tonumber(split("/", subnet.address_prefix)[1]) <= 27, false
      )
    ])
    error_message = "P3 address_prefix must be a canonical IPv4 network CIDR, /27 or larger (prefix length <= 27); IPv6, nulls, host bits, and malformed CIDRs are not allowed."
  }

  validation {
    condition = var.p3_hosting_subnets == null ? true : alltrue([
      for subnet in [var.p3_hosting_subnets.ingestion, var.p3_hosting_subnets.processing] : try(
        can(cidrnetmask(var.vnet_address_space)) &&
        tonumber(split("/", subnet.address_prefix)[1]) >= tonumber(split("/", var.vnet_address_space)[1]) &&
        cidrhost("${cidrhost(subnet.address_prefix, 0)}/${split("/", var.vnet_address_space)[1]}", 0) == cidrhost(var.vnet_address_space, 0), false
      )
    ])
    error_message = "Each P3 IPv4 subnet must be wholly contained within the Foundry VNet address space."
  }

  validation {
    condition = var.p3_hosting_subnets == null ? true : try(
      cidrhost(
        "${cidrhost(var.p3_hosting_subnets.ingestion.address_prefix, 0)}/${min(tonumber(split("/", var.p3_hosting_subnets.ingestion.address_prefix)[1]), tonumber(split("/", var.p3_hosting_subnets.processing.address_prefix)[1]))}",
        0
        ) != cidrhost(
        "${cidrhost(var.p3_hosting_subnets.processing.address_prefix, 0)}/${min(tonumber(split("/", var.p3_hosting_subnets.ingestion.address_prefix)[1]), tonumber(split("/", var.p3_hosting_subnets.processing.address_prefix)[1]))}",
        0
      ), false
    )
    error_message = "P3 ingestion and processing subnet CIDRs must not overlap."
  }

  validation {
    condition = var.p3_hosting_subnets == null ? true : alltrue([
      for subnet in [var.p3_hosting_subnets.ingestion, var.p3_hosting_subnets.processing] :
      subnet.route_table_id == null ? true : can(regex(
        "(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.Network/routeTables/[^/]+$",
        subnet.route_table_id
      ))
    ])
    error_message = "A supplied P3 route_table_id must be the resource ID of an approved existing Azure route table."
  }
}

variable "p3_cost_code" {
  description = "P3 cost code applied only to P3-specific network resources created by this landing-zone root."
  type        = string
  default     = "001.80173.801441.883210"
  nullable    = false

  validation {
    condition     = trimspace(var.p3_cost_code) != "" && !strcontains(upper(var.p3_cost_code), "REPLACE")
    error_message = "p3_cost_code must be the approved, non-placeholder P3 cost code."
  }
}

variable "p3_nsg_rules_approved" {
  description = "Explicit network-owner approval for the P3-specific NSG rule set. Required before P3 subnet or NSG associations are applied."
  type        = bool
  default     = false
  nullable    = false
}

variable "p3_use_recommended_nsg_rules" {
  description = "Use the P3 internal Container Apps workload-profile baseline. Custom rules extend or override the baseline by key; network approval remains required."
  type        = bool
  default     = false
  nullable    = false
}

variable "p3_nsg_security_rules" {
  description = "Customer-approved rules for each dedicated P3 hosting NSG. The Foundry shared NSG policy is not copied because it contains temporary and shared-workload rules."
  type = map(object({
    name                         = string
    priority                     = number
    direction                    = string
    access                       = string
    protocol                     = string
    source_port_range            = optional(string)
    source_port_ranges           = optional(set(string))
    destination_port_range       = optional(string)
    destination_port_ranges      = optional(set(string))
    source_address_prefix        = optional(string)
    source_address_prefixes      = optional(set(string))
    destination_address_prefix   = optional(string)
    destination_address_prefixes = optional(set(string))
    description                  = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for rule in values(var.p3_nsg_security_rules) :
      rule.access != "Allow" || !contains(
        concat(
          [lower(coalesce(rule.destination_address_prefix, "unused"))],
          [for prefix in coalesce(rule.destination_address_prefixes, toset([])) : lower(prefix)]
        ),
        "azureplatformdns"
      )
    ])
    error_message = "AzurePlatformDNS supports Deny rules only. Azure-provided DNS is allowed implicitly and bypasses ordinary NSG rules; do not add an AzurePlatformDNS Allow rule."
  }

  validation {
    condition = (
      length(distinct([for rule in values(var.p3_nsg_security_rules) : tostring(rule.priority)])) == length(var.p3_nsg_security_rules) &&
      alltrue([
        for rule in values(var.p3_nsg_security_rules) :
        can(regex("^[A-Za-z0-9_.-]{1,80}$", rule.name)) &&
        rule.priority >= 100 && rule.priority <= 4096 && floor(rule.priority) == rule.priority &&
        contains(["Inbound", "Outbound"], rule.direction) &&
        contains(["Allow", "Deny"], rule.access) &&
        contains(["*", "Tcp", "Udp", "Icmp", "Ah", "Esp"], rule.protocol) &&
        (try(rule.source_port_range != null, false) != (length(coalesce(rule.source_port_ranges, toset([]))) > 0)) &&
        (try(rule.destination_port_range != null, false) != (length(coalesce(rule.destination_port_ranges, toset([]))) > 0)) &&
        (try(rule.source_address_prefix != null, false) != (length(coalesce(rule.source_address_prefixes, toset([]))) > 0)) &&
        (try(rule.destination_address_prefix != null, false) != (length(coalesce(rule.destination_address_prefixes, toset([]))) > 0))
      ])
    )
    error_message = "P3 NSG rules need unique priorities 100-4096, valid Azure rule values, and exactly one source/destination port and address selector."
  }
}

locals {
  p3_hosting_subnets = var.p3_hosting_subnets == null ? {} : {
    ingestion  = var.p3_hosting_subnets.ingestion
    processing = var.p3_hosting_subnets.processing
  }
  p3_common_prefix_length = try(min(
    tonumber(split("/", var.p3_hosting_subnets.ingestion.address_prefix)[1]),
    tonumber(split("/", var.p3_hosting_subnets.processing.address_prefix)[1])
  ), 0)
  p3_managed_subnet_prefixes = flatten([
    for subnet in module.ai_foundry_landing_zone.subnets : subnet.address_prefixes
  ])
}

# AVM subnet 0.16.0 does not expose delegation actions. Use the locked AzureRM
# provider here so join/action is explicit without patching or dual-owning AVM resources.
resource "azurerm_subnet" "p3_hosting" {
  for_each = local.p3_hosting_subnets

  name                 = each.value.name
  resource_group_name  = var.resource_group_name
  virtual_network_name = var.vnet_name
  address_prefixes     = [each.value.address_prefix]

  delegation {
    name = "Microsoft.App.environments"
    service_delegation {
      name    = "Microsoft.App/environments"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }

  depends_on = [module.ai_foundry_landing_zone]

  lifecycle {
    precondition {
      condition     = var.p3_nsg_rules_approved && length(local.p3_effective_nsg_rules[each.key]) > 0
      error_message = "P3 subnets cannot be created until the network owner supplies and approves explicit P3-specific NSG rules."
    }
    precondition {
      condition = alltrue([
        for subnet in module.ai_foundry_landing_zone.subnets : try(lower(each.value.name) != lower(subnet.name), false)
      ])
      error_message = "P3 subnet names must not collide with any enabled Foundry-managed subnet name."
    }
    precondition {
      condition = alltrue([for prefix in local.p3_managed_subnet_prefixes : try(
        cidrhost("${cidrhost(each.value.address_prefix, 0)}/${min(tonumber(split("/", each.value.address_prefix)[1]), tonumber(split("/", prefix)[1]))}", 0) !=
        cidrhost("${cidrhost(prefix, 0)}/${min(tonumber(split("/", each.value.address_prefix)[1]), tonumber(split("/", prefix)[1]))}", 0), false
      )])
      error_message = "P3 subnet CIDRs must not overlap any enabled Foundry-managed subnet prefix."
    }
  }
}

resource "azurerm_network_security_group" "p3_hosting" {
  for_each = local.p3_hosting_subnets

  name                = "${var.name_prefix}-nsg-p3-${each.key}-${var.environment}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags = merge(local.tags, {
    Application = "P3"
    Workload    = "P3"
    CostCode    = var.p3_cost_code
  })

  dynamic "security_rule" {
    for_each = local.p3_effective_nsg_rules[each.key]
    content {
      name                         = security_rule.value.name
      priority                     = security_rule.value.priority
      direction                    = security_rule.value.direction
      access                       = security_rule.value.access
      protocol                     = security_rule.value.protocol
      source_port_range            = try(security_rule.value.source_port_range, null)
      source_port_ranges           = try(security_rule.value.source_port_ranges, null)
      destination_port_range       = try(security_rule.value.destination_port_range, null)
      destination_port_ranges      = try(security_rule.value.destination_port_ranges, null)
      source_address_prefix        = try(security_rule.value.source_address_prefix, null)
      source_address_prefixes      = try(security_rule.value.source_address_prefixes, null)
      destination_address_prefix   = try(security_rule.value.destination_address_prefix, null)
      destination_address_prefixes = try(security_rule.value.destination_address_prefixes, null)
      description                  = try(security_rule.value.description, null)
    }
  }

  lifecycle {
    precondition {
      condition     = var.p3_nsg_rules_approved && length(local.p3_effective_nsg_rules[each.key]) > 0
      error_message = "P3 subnet onboarding is blocked until the network owner supplies and approves explicit P3-specific NSG rules."
    }
    precondition {
      condition = (
        length(distinct([for rule in values(local.p3_effective_nsg_rules[each.key]) : "${rule.direction}:${rule.priority}"])) == length(local.p3_effective_nsg_rules[each.key]) &&
        length(distinct([for rule in values(local.p3_effective_nsg_rules[each.key]) : lower(rule.name)])) == length(local.p3_effective_nsg_rules[each.key])
      )
      error_message = "Combined P3 baseline and custom rules must have unique names and unique priorities per direction; override a baseline map key or use an unused priority."
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "p3_hosting" {
  for_each = local.p3_hosting_subnets

  subnet_id                 = azurerm_subnet.p3_hosting[each.key].id
  network_security_group_id = azurerm_network_security_group.p3_hosting[each.key].id
}

resource "azurerm_subnet_route_table_association" "p3_hosting" {
  for_each = { for role, subnet in local.p3_hosting_subnets : role => subnet if subnet.route_table_id != null }

  subnet_id      = azurerm_subnet.p3_hosting[each.key].id
  route_table_id = each.value.route_table_id
}

output "p3_network" {
  description = "Non-secret P3 handoff after Foundry network apply. Pass network to P3 var.network; private endpoint subnet reuse and effective connectivity need separate approval. Null when disabled."
  value = var.p3_hosting_subnets == null ? null : {
    network = {
      resource_group_name          = var.resource_group_name
      virtual_network_name         = var.vnet_name
      ingestion_subnet_name        = azurerm_subnet.p3_hosting["ingestion"].name
      processing_subnet_name       = azurerm_subnet.p3_hosting["processing"].name
      private_endpoint_subnet_name = var.private_endpoint_subnet_name
    }
    virtual_network_id         = module.ai_foundry_landing_zone.virtual_network.resource_id
    private_endpoint_subnet_id = "${module.ai_foundry_landing_zone.virtual_network.resource_id}/subnets/${var.private_endpoint_subnet_name}"
    hosting_subnets = {
      for role, subnet in azurerm_subnet.p3_hosting : role => {
        id                        = subnet.id
        address_prefix            = local.p3_hosting_subnets[role].address_prefix
        network_security_group_id = azurerm_network_security_group.p3_hosting[role].id
        route_table_id            = local.p3_hosting_subnets[role].route_table_id
      }
    }
  }
  depends_on = [
    azurerm_subnet_network_security_group_association.p3_hosting,
    azurerm_network_security_group.p3_hosting,
    azurerm_subnet_route_table_association.p3_hosting
  ]
}
