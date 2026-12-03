locals {
  p3_platform_https_destinations = {
    registry   = { tag = "MicrosoftContainerRegistry", priority = 300 }
    frontdoor  = { tag = "AzureFrontDoor.FirstParty", priority = 310 }
    identity   = { tag = "AzureActiveDirectory", priority = 320 }
    monitoring = { tag = "AzureMonitor", priority = 330 }
    storage    = { tag = "Storage.${var.location}", priority = 340 }
  }

  # Each environment needs unrestricted traffic within its own infrastructure
  # subnet, not between ingestion, processing, or the shared Foundry agents.
  p3_effective_nsg_rules = {
    for role, subnet in local.p3_hosting_subnets : role => merge(
      { for key, rule in merge(
        {
          for direction in ["Inbound", "Outbound"] : "same_subnet_${lower(direction)}" => {
            name                       = "Allow-P3-SameSubnet-${direction}"
            priority                   = direction == "Inbound" ? 100 : 110
            direction                  = direction
            access                     = "Allow"
            protocol                   = "*"
            source_port_range          = "*"
            destination_port_range     = "*"
            source_address_prefix      = subnet.address_prefix
            destination_address_prefix = subnet.address_prefix
            description                = "Container Apps infrastructure communication within this environment only."
          }
        },
        {
          load_balancer_in = {
            name                       = "Allow-P3-LoadBalancer-Probes"
            priority                   = 120
            direction                  = "Inbound"
            access                     = "Allow"
            protocol                   = "Tcp"
            source_port_range          = "*"
            destination_port_range     = "30000-32767"
            source_address_prefix      = "AzureLoadBalancer"
            destination_address_prefix = subnet.address_prefix
            description                = "Container Apps internal load balancer health probes."
          }
          private_endpoints_out = {
            name                       = "Allow-P3-PrivateEndpoints-TLS"
            priority                   = 200
            direction                  = "Outbound"
            access                     = "Allow"
            protocol                   = "Tcp"
            source_port_range          = "*"
            destination_port_ranges    = toset(["443", "5671"])
            source_address_prefix      = subnet.address_prefix
            destination_address_prefix = var.private_endpoint_subnet_address_prefix
            description                = "HTTPS data services and Service Bus AMQP TLS in the reused PE subnet; SQL is disabled."
          }
        },
        # Azure DNS bypasses ordinary NSG rules. AzurePlatformDNS is a
        # deny-only opt-out tag, not a destination for an explicit Allow rule.
        length(var.dns_servers) > 0 ? {
          custom_dns_out = {
            name                         = "Allow-P3-Custom-DNS"
            priority                     = 220
            direction                    = "Outbound"
            access                       = "Allow"
            protocol                     = "*"
            source_port_range            = "*"
            destination_port_range       = "53"
            source_address_prefix        = subnet.address_prefix
            destination_address_prefixes = var.dns_servers
            description                  = "Explicitly configured VNet DNS servers only."
          }
        } : {},
        {
          for key, destination in local.p3_platform_https_destinations : "platform_${key}_out" => {
            name                       = "Allow-P3-${key}-HTTPS"
            priority                   = destination.priority
            direction                  = "Outbound"
            access                     = "Allow"
            protocol                   = "Tcp"
            source_port_range          = "*"
            destination_port_range     = "443"
            source_address_prefix      = subnet.address_prefix
            destination_address_prefix = destination.tag
            description                = "Required Container Apps workload-profile platform dependency."
          }
        },
        {
          for direction in ["Inbound", "Outbound"] : "deny_other_${lower(direction)}" => {
            name                       = "Deny-P3-Other-${direction}"
            priority                   = direction == "Inbound" ? 4090 : 4091
            direction                  = direction
            access                     = "Deny"
            protocol                   = "*"
            source_port_range          = "*"
            destination_port_range     = "*"
            source_address_prefix      = "*"
            destination_address_prefix = "*"
            description                = "Override default VNet/Internet allows; add reviewed workload exceptions above this rule."
          }
        }
      ) : key => rule if var.p3_use_recommended_nsg_rules },
      var.p3_nsg_security_rules
    )
  }
}
