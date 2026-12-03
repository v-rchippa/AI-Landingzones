output "vnet_id" {
  value = var.use_existing_vnet ? data.azurerm_virtual_network.existing[0].id : azurerm_virtual_network.citadel[0].id
}

output "apim_subnet_id" {
  value      = var.use_existing_vnet ? data.azurerm_subnet.existing_apim[0].id : azurerm_subnet.apim[0].id
  depends_on = [azurerm_subnet_network_security_group_association.apim]
}

output "pe_subnet_id" {
  value = var.use_existing_vnet ? data.azurerm_subnet.existing_pe[0].id : azurerm_subnet.pe[0].id
}

output "logic_app_subnet_id" {
  value = var.use_existing_vnet ? data.azurerm_subnet.existing_logic_app[0].id : azurerm_subnet.logic_app[0].id
}

output "dns_zone_ids" {
  description = <<-EOT
    Map of DNS zone keys (snake_case) to their resource IDs. Child modules consume
    this via `module.networking.dns_zone_ids["<key>"]`.

    Resolution order:
      1. BYO zones from `var.existing_private_dns_zones` (accepts both Bicep
         camelCase — e.g. `keyVault`, `cosmosDb`, `storageBlob` — and TF
         snake_case keys).
      2. Existing zones derived from `var.dns_subscription_id` and
        `var.dns_zone_rg`.
      3. Newly-created zones (when `var.create_dns_zones = true`).

    BYO entries override created zones for the same logical key, which allows
    partial BYO (some zones created, some referenced from another subscription).
  EOT
  value = merge(
    var.create_dns_zones ? {
      for k, v in azurerm_private_dns_zone.zones : k => v.id
    } : {},
    !var.create_dns_zones && var.dns_subscription_id != "" && var.dns_zone_rg != "" ? {
      for k, v in local.dns_zone_names : k => "/subscriptions/${var.dns_subscription_id}/resourceGroups/${var.dns_zone_rg}/providers/Microsoft.Network/privateDnsZones/${v}"
    } : {},
    # Normalize Bicep camelCase → TF snake_case keys. Unknown keys pass through.
    {
      for k, v in var.existing_private_dns_zones : lookup(local.byo_key_map, k, k) => v
      if v != ""
    },
  )
}

output "agent_subnet_id" {
  value = var.enable_agent_subnet ? (
    var.use_existing_vnet
    ? try(data.azurerm_subnet.existing_agent[0].id, "")
    : try(azurerm_subnet.agent[0].id, "")
  ) : ""
}
output "agent_subnet_name" {
  value = var.enable_agent_subnet ? var.agent_subnet_name : ""
}