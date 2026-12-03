output "virtual_network" {
  description = "Foundry spoke virtual network details. Provide its resource ID to the customer networking team for VWAN connection."
  value       = module.ai_foundry_landing_zone.virtual_network
}

output "subnets" {
  description = "Foundry subnet map and allocated address prefixes."
  value       = module.ai_foundry_landing_zone.subnets
}

output "log_analytics_workspace_id" {
  description = "Resource ID of the workload Log Analytics workspace."
  value       = module.ai_foundry_landing_zone.log_analytics_workspace_id
}
