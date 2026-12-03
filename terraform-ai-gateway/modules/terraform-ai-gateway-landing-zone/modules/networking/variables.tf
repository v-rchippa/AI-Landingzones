variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "tags" { type = map(string) }
variable "use_existing_vnet" { type = bool }
variable "existing_vnet_rg" { type = string }
variable "vnet_name" { type = string }
variable "vnet_address_prefix" { type = string }
variable "apim_subnet_name" { type = string }
variable "apim_subnet_prefix" { type = string }
variable "pe_subnet_name" { type = string }
variable "pe_subnet_prefix" { type = string }
variable "logic_app_subnet_name" { type = string }
variable "logic_app_subnet_prefix" { type = string }
variable "enable_agent_subnet" { type = bool }
variable "agent_subnet_name" { type = string }
variable "agent_subnet_prefix" { type = string }
variable "apim_network_type" { type = string }
variable "is_apim_vnet" { type = bool }
variable "apim_v2_outbound_vnet_integration" {
  type    = bool
  default = false
}
variable "dns_servers" {
  type    = list(string)
  default = []
}
variable "create_dns_zones" { type = bool }
variable "enable_logic_app_private_endpoint" {
  type    = bool
  default = false
}

# When AMPLS (Azure Monitor Private Link Scope) is NOT enabled, the
# privatelink.monitor.azure.com zone must NOT be linked to the VNet: an empty
# linked zone hijacks and blackholes App Insights / Azure Monitor ingestion DNS
# for every resource in the VNet (APIM gateway, Logic App, etc.), silently
# breaking all Application Insights telemetry while Log Analytics keeps working.
variable "use_azure_monitor_private_link_scope" {
  type    = bool
  default = false
}
variable "dns_zone_rg" { type = string }
variable "dns_subscription_id" { type = string }
variable "existing_private_dns_zones" { type = map(string) }

# Customer rules that match the VH1 hub firewall policy. Applied as inline
# security_rule blocks, so every NSG rule stays in this Terraform state.
variable "custom_nsg_security_rules" {
  description = "Extra inbound/outbound rules added to the APIM, private endpoint, Logic App, and agent subnet NSGs. Empty adds no rules."
  type = map(object({
    name                         = string
    priority                     = number
    direction                    = string
    access                       = string
    protocol                     = string
    description                  = optional(string)
    source_port_range            = optional(string)
    destination_port_range       = optional(string)
    destination_port_ranges      = optional(set(string))
    source_address_prefix        = optional(string)
    source_address_prefixes      = optional(set(string))
    destination_address_prefix   = optional(string)
    destination_address_prefixes = optional(set(string))
  }))
  default = {}
}
