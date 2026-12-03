# AI Gateway reference landing zone - dev review example.
# Replace REPLACE_* values before planning. Names and CIDRs are examples only.
# Empty custom rules retain module/Azure defaults, not a hardened network policy.

subscription_id              = "REPLACE_GATEWAY_SUBSCRIPTION_ID"
environment_name             = "ai-gateway-dev"
location                     = "eastus2"
resource_group_name          = "rg-ai-gateway-dev"
use_existing_resource_group  = false
purge_soft_delete_on_destroy = false

vnet_name                                  = "vnet-ai-gateway-dev"
use_existing_vnet                          = false
vnet_address_prefix                        = "10.10.0.0/16"
apim_subnet_name                           = "snet-apim"
apim_subnet_prefix                         = "10.10.0.0/23"
private_endpoint_subnet_name               = "snet-gateway-private-endpoints"
private_endpoint_subnet_prefix             = "10.10.16.0/24"
logic_app_subnet_name                      = "snet-logic-app"
logic_app_subnet_prefix                    = "10.10.2.0/23"
enable_agent_subnet                        = false
foundry_network_injection_enabled          = false
dns_servers                                = []
custom_nsg_security_rules                  = {}
use_enterprise_private_dns                 = true
enterprise_private_dns_subscription_id     = "REPLACE_DNS_SUBSCRIPTION_ID"
enterprise_private_dns_resource_group_name = "REPLACE_DNS_RESOURCE_GROUP"

enable_apim_gateway               = true
apim_service_name                 = "REPLACE_APIM_NAME"
apim_sku                          = "StandardV2"
apim_sku_units                    = 1
apim_network_type                 = "None"
apim_v2_outbound_vnet_integration = true
apim_v2_use_private_endpoint      = true
apim_v2_public_network_access     = false
apim_publisher_email              = "REPLACE_PUBLISHER_EMAIL"
apim_publisher_name               = "AI Platform Team"

purge_protection_enabled         = true
rbac_authorization_enabled       = true
soft_delete_retention_days       = 90
network_acl_default_action       = "Deny"
kv_public_network_access_enabled = false
kv_auto_detect_deployer_ip       = false
kv_deployer_ip_rules             = []
create_apim_gateway_key_secret   = false
key_vault_name                   = "REPLACE_VAULT_NAME"

use_existing_log_analytics     = false
existing_log_analytics_id      = ""
log_analytics_sku              = "PerGB2018"
log_analytics_retention_days   = 30
create_app_insights_dashboards = true
log_analytics_name             = "law-ai-gateway-dev"
enable_platform_alerts         = true
platform_alert_email_receivers = ["REPLACE_ALERT_EMAIL"]

cosmos_db_public_access             = "Disabled"
cosmos_db_account_name              = "REPLACE_COSMOS_ACCOUNT_NAME"
cosmos_db_offer_type                = "Standard"
cosmos_db_kind                      = "GlobalDocumentDB"
cosmos_db_enable_serverless         = true
cosmos_db_consistency_level         = "Session"
cosmos_db_backup_type               = "Periodic"
cosmos_db_backup_storage_redundancy = "Local"
cosmos_db_rus                       = 400
eventhub_network_access             = "Disabled"
eventhub_namespace_name             = "REPLACE_EVENTHUB_NAMESPACE"
eventhub_sku                        = "Standard"
eventhub_capacity_units             = 1
eventhub_auto_inflate_enabled       = true
eventhub_maximum_throughput_units   = 20
eventhub_partition_count            = 4
eventhub_message_retention_days     = 7
enable_redis_cache                  = true
redis_sku_name                      = "Balanced_B10"
redis_sku_capacity                  = 2
redis_public_network_access         = "Disabled"
redis_name                          = "REPLACE_REDIS_NAME"

ai_foundry_instances             = []
ai_foundry_models                = []
ai_foundry_external_access       = false
enable_foundry_apim_connection   = false
external_foundry_subscription_id = ""
external_foundry_resource_ids    = []
external_foundry_endpoint        = ""
llm_backend_config               = []
extra_llm_backends               = []

enable_logic_app_private_endpoint               = false
logic_app_site_public_network_access_enabled    = true
logic_app_private_access_verified               = false
logic_app_storage_public_network_access_enabled = false
enable_logic_app_storage_diagnostics             = true
enable_key_vault_diagnostics                     = true
enable_redis_diagnostics                         = true

enable_api_center                     = true
enable_api_center_onboarding          = true
api_center_sku                        = "Free"
api_center_name                       = "REPLACE_API_CENTER_NAME"
apic_location                         = "eastus2"
enable_azure_ai_search                = true
ai_search_instances                   = []
enable_openai_realtime                = true
enable_document_intelligence          = true
enable_ai_model_inference             = true
enable_unified_ai_api                 = true
enable_pii_redaction                  = false
enable_pii_anonymization              = false
enable_content_safety                 = false
enable_ai_gateway_pii_redaction       = false
configure_circuit_breaker             = true
enable_embeddings_backend             = false
embeddings_backend_url                = ""
primary_foundry_embedding_model_name  = ""
enable_entra_id_setup                 = true
enable_jwt_auth                       = true
entra_auth_enabled                    = true
entra_tenant_id                       = ""
entra_client_id                       = ""
entra_audience                        = ""
is_mcp_sample_deployed                = false
enable_logic_app_code_deploy          = false
logic_app_sku_tier                    = "WorkflowStandard"
logic_app_sku_size                    = "WS1"
logic_app_name                        = "REPLACE_LOGIC_APP_NAME"
logic_app_storage_account_name        = "REPLACE_STORAGE_NAME"
use_azure_monitor_private_link_scope  = false
azure_monitor_private_link_scope_name = "ampls-ai-gateway-dev"

azure_monitor_log_settings = {
  enabled                 = true
  log_request_body_bytes  = 0
  log_response_body_bytes = 0
}
app_insights_log_settings = {
  enabled                 = true
  log_request_body_bytes  = 0
  log_response_body_bytes = 0
  sampling_percentage    = 100
}

tags = {
  Environment = "Development"
  Application = "AI Gateway"
  Description = "Reference AI landing zone"
  ManagedBy   = "Terraform"
  CostCode    = "REPLACE_COST_CODE"
  Owner       = "REPLACE_OWNER"
  Department  = "REPLACE_DEPARTMENT"
  Team        = "REPLACE_TEAM"
  Criticality = "Medium"
  DataClass   = "REPLACE_DATA_CLASSIFICATION"
}