# AI Foundry reference landing zone - dev review example.
# Replace REPLACE_* values before planning. Names and CIDRs are examples only.
# Empty custom rules retain module/Azure defaults, not a hardened network policy.

subscription_id     = "REPLACE_FOUNDRY_SUBSCRIPTION_ID"
environment         = "dev"
location            = "eastus2"
resource_group_name = "rg-ai-foundry-dev"
name_prefix         = "aifnddev"

vnet_name                              = "vnet-ai-foundry-dev"
vnet_address_space                     = "10.20.0.0/16"
agent_subnet_name                      = "snet-foundry-agents"
agent_subnet_address_prefix            = "10.20.0.0/20"
private_endpoint_subnet_name           = "snet-foundry-private-endpoints"
private_endpoint_subnet_address_prefix = "10.20.16.0/24"
dns_servers                            = []
nsg_security_rules                     = {}
enterprise_private_dns_subscription_id     = "REPLACE_DNS_SUBSCRIPTION_ID"
enterprise_private_dns_resource_group_name = "REPLACE_DNS_RESOURCE_GROUP"

jump_vm                      = null
workload_subnet              = null
p3_hosting_subnets           = null
p3_cost_code                 = "example-cost-code"
p3_nsg_rules_approved        = false
p3_use_recommended_nsg_rules = false
p3_nsg_security_rules        = {}

foundry_name                                = "REPLACE_FOUNDRY_ACCOUNT_NAME"
ai_foundry_sku                              = "S0"
enable_agent_network_injection              = true
log_analytics_public_network_access_enabled = false
retain_firewall_public_ip                   = false
apim_placeholder_publisher_email            = "noreply@example.invalid"

enable_ai_search                    = true
ai_search_name                      = "REPLACE_SEARCH_NAME"
ai_search_sku                       = "standard"
ai_search_semantic_search_sku        = "standard"
ai_search_replica_count              = 2
ai_search_partition_count            = 1
enable_cosmos_db                    = true
cosmos_db_name                      = "REPLACE_COSMOS_ACCOUNT_NAME"
cosmos_db_total_throughput_limit     = -1
cosmos_db_backup_type               = "Periodic"
cosmos_db_backup_tier               = null
cosmos_db_backup_storage_redundancy = "Geo"
enable_key_vault                    = true
key_vault_name                      = "REPLACE_VAULT_NAME"
key_vault_sku                       = "standard"
enable_storage_account             = true
storage_account_name               = "REPLACE_STORAGE_NAME"
storage_account_kind               = "StorageV2"
storage_account_tier               = "Standard"
storage_account_replication_type   = "ZRS"
storage_account_access_tier        = "Hot"

projects = {
  primary = {
    name         = "project-ai-dev"
    display_name = "AI Development"
    description  = "Reference project for AI workload development."
  }
}
model_deployments = {}

enable_workload_diagnostics    = true
enable_platform_alerts         = true
platform_alert_email_receivers = ["REPLACE_ALERT_EMAIL"]
enable_telemetry               = true

tags = {
  Application = "AI Foundry"
  Description = "Reference AI landing zone"
  CostCode    = "REPLACE_COST_CODE"
  Owner       = "REPLACE_OWNER"
  Department  = "REPLACE_DEPARTMENT"
  Team        = "REPLACE_TEAM"
  Criticality = "Medium"
  DataClass   = "REPLACE_DATA_CLASSIFICATION"
}