output "resource_group_name" {
  description = "Name of the deployed resource group."
  value       = module.ai_gateway_landing_zone.resource_group_name
}

output "apim_gateway_url" {
  description = "API Management gateway URL."
  value       = module.ai_gateway_landing_zone.apim_gateway_url
}

output "apim_name" {
  description = "API Management service name."
  value       = module.ai_gateway_landing_zone.apim_name
}

output "key_vault_uri" {
  description = "Key Vault URI."
  value       = module.ai_gateway_landing_zone.key_vault_uri
}

output "vnet_id" {
  description = "Virtual network resource ID."
  value       = module.ai_gateway_landing_zone.vnet_id
}