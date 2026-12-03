locals {
  required_private_dns_zones = merge(
    {
      key_vault     = "privatelink.vaultcore.azure.net"
      cosmos_db     = "privatelink.documents.azure.com"
      event_hub     = "privatelink.servicebus.windows.net"
      storage_blob  = "privatelink.blob.core.windows.net"
      storage_file  = "privatelink.file.core.windows.net"
      storage_table = "privatelink.table.core.windows.net"
      storage_queue = "privatelink.queue.core.windows.net"
    },
    var.enable_redis_cache ? { redis = "privatelink.redis.azure.net" } : {},
    var.use_azure_monitor_private_link_scope ? { monitor = "privatelink.monitor.azure.com" } : {},
    var.apim_v2_use_private_endpoint ? { apim_gateway = "privatelink.azure-api.net" } : {},
    var.enable_logic_app_private_endpoint ? { logic_app = "privatelink.azurewebsites.net" } : {},
    length(var.ai_foundry_instances) > 0 ? {
      cognitive_services = "privatelink.cognitiveservices.azure.com"
      openai             = "privatelink.openai.azure.com"
      ai_services        = "privatelink.services.ai.azure.com"
    } : {},
  )
}

data "azurerm_private_dns_zone" "enterprise" {
  provider = azurerm.enterprise_dns
  for_each = var.use_enterprise_private_dns ? local.required_private_dns_zones : {}

  name                = each.value
  resource_group_name = var.enterprise_private_dns_resource_group_name
}

module "ai_gateway_landing_zone" {
  source = "./modules/terraform-ai-gateway-landing-zone"

  subscription_id              = var.subscription_id
  environment_name             = var.environment_name
  location                     = var.location
  resource_group_name          = var.resource_group_name
  use_existing_resource_group  = var.use_existing_resource_group
  purge_soft_delete_on_destroy = var.purge_soft_delete_on_destroy
  tags                         = var.tags

  vnet_name                                       = var.vnet_name
  use_existing_vnet                               = var.use_existing_vnet
  existing_vnet_rg                                = var.existing_vnet_rg
  vnet_address_prefix                             = var.vnet_address_prefix
  dns_servers                                     = var.dns_servers
  enable_logic_app_private_endpoint               = var.enable_logic_app_private_endpoint
  logic_app_site_public_network_access_enabled    = var.logic_app_site_public_network_access_enabled
  logic_app_private_access_verified               = var.logic_app_private_access_verified
  logic_app_storage_public_network_access_enabled = var.logic_app_storage_public_network_access_enabled
  enable_logic_app_storage_diagnostics            = var.enable_logic_app_storage_diagnostics
  enable_key_vault_diagnostics                    = var.enable_key_vault_diagnostics
  enable_redis_diagnostics                        = var.enable_redis_diagnostics
  apim_subnet_name                                = var.apim_subnet_name
  apim_subnet_prefix                              = var.apim_subnet_prefix
  private_endpoint_subnet_name                    = var.private_endpoint_subnet_name
  private_endpoint_subnet_prefix                  = var.private_endpoint_subnet_prefix
  logic_app_subnet_name                           = var.logic_app_subnet_name
  logic_app_subnet_prefix                         = var.logic_app_subnet_prefix
  enable_agent_subnet                             = var.enable_agent_subnet
  foundry_network_injection_enabled               = var.foundry_network_injection_enabled
  custom_nsg_security_rules                       = var.custom_nsg_security_rules
  dns_zone_rg                                     = var.dns_zone_rg
  dns_subscription_id                             = var.dns_subscription_id
  existing_private_dns_zones                      = { for key, zone in data.azurerm_private_dns_zone.enterprise : key => zone.id }

  enable_apim_gateway               = var.enable_apim_gateway
  apim_service_name                 = var.apim_service_name
  apim_sku                          = var.apim_sku
  apim_sku_units                    = var.apim_sku_units
  apim_network_type                 = var.apim_network_type
  apim_v2_use_private_endpoint      = var.apim_v2_use_private_endpoint
  apim_v2_public_network_access     = var.apim_v2_public_network_access
  apim_v2_outbound_vnet_integration = var.apim_v2_outbound_vnet_integration
  apim_publisher_email              = var.apim_publisher_email
  apim_publisher_name               = var.apim_publisher_name

  purge_protection_enabled         = var.purge_protection_enabled
  rbac_authorization_enabled       = var.rbac_authorization_enabled
  soft_delete_retention_days       = var.soft_delete_retention_days
  network_acl_default_action       = var.network_acl_default_action
  kv_public_network_access_enabled = var.kv_public_network_access_enabled
  kv_auto_detect_deployer_ip       = var.kv_auto_detect_deployer_ip
  kv_deployer_ip_rules             = var.kv_deployer_ip_rules
  create_apim_gateway_key_secret   = var.create_apim_gateway_key_secret
  key_vault_name                   = var.key_vault_name

  use_existing_log_analytics     = var.use_existing_log_analytics
  existing_log_analytics_id      = var.existing_log_analytics_id
  create_app_insights_dashboards = var.create_app_insights_dashboards
  log_analytics_name             = var.log_analytics_name
  log_analytics_retention_days   = var.log_analytics_retention_days

  cosmos_db_public_access             = var.cosmos_db_public_access
  cosmos_db_rus                       = var.cosmos_db_rus
  cosmos_db_account_name              = var.cosmos_db_account_name
  cosmos_db_enable_serverless         = var.cosmos_db_enable_serverless
  cosmos_db_backup_storage_redundancy = var.cosmos_db_backup_storage_redundancy
  eventhub_network_access             = var.eventhub_network_access
  eventhub_capacity_units             = var.eventhub_capacity_units
  eventhub_partition_count            = var.eventhub_partition_count
  eventhub_namespace_name             = var.eventhub_namespace_name
  enable_redis_cache                  = var.enable_redis_cache
  redis_sku_name                      = var.redis_sku_name
  redis_sku_capacity                  = var.redis_sku_capacity
  redis_public_network_access         = var.redis_public_network_access
  redis_name                          = var.redis_name

  ai_foundry_instances           = var.ai_foundry_instances
  ai_foundry_models              = var.ai_foundry_models
  ai_foundry_external_access     = var.ai_foundry_external_access
  llm_backend_config             = var.llm_backend_config
  extra_llm_backends             = var.extra_llm_backends
  enable_foundry_apim_connection = var.enable_foundry_apim_connection
  external_foundry_endpoint      = var.external_foundry_endpoint

  enable_api_center                     = var.enable_api_center
  enable_api_center_onboarding          = var.enable_api_center_onboarding
  api_center_sku                        = var.api_center_sku
  api_center_name                       = var.api_center_name
  apic_location                         = var.apic_location
  enable_azure_ai_search                = var.enable_azure_ai_search
  ai_search_instances                   = var.ai_search_instances
  enable_openai_realtime                = var.enable_openai_realtime
  enable_document_intelligence          = var.enable_document_intelligence
  enable_ai_model_inference             = var.enable_ai_model_inference
  enable_unified_ai_api                 = var.enable_unified_ai_api
  enable_pii_redaction                  = var.enable_pii_redaction
  enable_pii_anonymization              = var.enable_pii_anonymization
  enable_content_safety                 = var.enable_content_safety
  enable_ai_gateway_pii_redaction       = var.enable_ai_gateway_pii_redaction
  configure_circuit_breaker             = var.configure_circuit_breaker
  enable_embeddings_backend             = var.enable_embeddings_backend
  embeddings_backend_url                = var.embeddings_backend_url
  primary_foundry_embedding_model_name  = var.primary_foundry_embedding_model_name
  enable_entra_id_setup                 = var.enable_entra_id_setup
  enable_jwt_auth                       = var.enable_jwt_auth
  entra_auth_enabled                    = var.entra_auth_enabled
  entra_tenant_id                       = var.entra_tenant_id
  entra_client_id                       = var.entra_client_id
  entra_audience                        = var.entra_audience
  is_mcp_sample_deployed                = var.is_mcp_sample_deployed
  enable_logic_app_code_deploy          = var.enable_logic_app_code_deploy
  logic_app_sku_tier                    = var.logic_app_sku_tier
  logic_app_sku_size                    = var.logic_app_sku_size
  logic_app_name                        = var.logic_app_name
  logic_app_storage_account_name        = var.logic_app_storage_account_name
  use_azure_monitor_private_link_scope  = var.use_azure_monitor_private_link_scope
  azure_monitor_private_link_scope_name = var.azure_monitor_private_link_scope_name
  azure_monitor_log_settings            = var.azure_monitor_log_settings
  app_insights_log_settings             = var.app_insights_log_settings
}

resource "azurerm_role_assignment" "apim_external_foundry_user" {
  provider = azurerm.foundry
  for_each = var.external_foundry_resource_ids

  scope                = each.value
  role_definition_name = "Cognitive Services User"
  principal_id         = module.ai_gateway_landing_zone.apim_managed_identity_principal_id
  principal_type       = "ServicePrincipal"
}

resource "terraform_data" "customer_configuration_compatibility" {
  input = {
    enable_apim_gateway                   = var.enable_apim_gateway
    cosmos_db_offer_type                  = var.cosmos_db_offer_type
    cosmos_db_kind                        = var.cosmos_db_kind
    cosmos_db_enable_serverless           = var.cosmos_db_enable_serverless
    cosmos_db_consistency_level           = var.cosmos_db_consistency_level
    cosmos_db_backup_type                 = var.cosmos_db_backup_type
    cosmos_db_backup_storage_redundancy   = var.cosmos_db_backup_storage_redundancy
    eventhub_sku                          = var.eventhub_sku
    eventhub_auto_inflate_enabled         = var.eventhub_auto_inflate_enabled
    eventhub_maximum_throughput_units     = var.eventhub_maximum_throughput_units
    eventhub_message_retention_days       = var.eventhub_message_retention_days
    log_analytics_sku                     = var.log_analytics_sku
    log_analytics_retention_days          = var.log_analytics_retention_days
    azure_monitor_private_link_scope_name = var.azure_monitor_private_link_scope_name
  }

  lifecycle {
    precondition {
      condition = (
        var.cosmos_db_offer_type == "Standard" &&
        var.cosmos_db_kind == "GlobalDocumentDB" &&
        var.cosmos_db_consistency_level == "Session" &&
        var.cosmos_db_backup_type == "Periodic" &&
        contains(["Local", "Geo", "Zone"], var.cosmos_db_backup_storage_redundancy) &&
        var.eventhub_sku == "Standard" &&
        var.eventhub_auto_inflate_enabled &&
        var.eventhub_maximum_throughput_units == 20 &&
        var.eventhub_message_retention_days == 7 &&
        var.log_analytics_sku == "PerGB2018" &&
        var.log_analytics_retention_days >= 30 &&
        var.log_analytics_retention_days <= 730 &&
        (!var.use_azure_monitor_private_link_scope || var.azure_monitor_private_link_scope_name != "")
      )
      error_message = "Customer settings exceed the vendored module's supported contract. Cosmos must use Standard/GlobalDocumentDB, Session consistency and Periodic backups; Event Hubs must use Standard with auto-inflate/max 20 and retention 7; Log Analytics must use PerGB2018 with 30-730 days. Do not silently ignore unsupported settings."
    }
  }
}