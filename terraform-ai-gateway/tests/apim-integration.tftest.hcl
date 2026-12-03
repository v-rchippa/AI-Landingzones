mock_provider "azurerm" {
  mock_resource "azurerm_api_management" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ApiManagement/service/test"
    }
  }
}
mock_provider "azapi" {}
mock_provider "time" {}

variables {
  subscription_id                   = "00000000-0000-0000-0000-000000000001"
  resource_group_name               = "test"
  location                          = "westus3"
  tags                              = {}
  apim_name                         = "test"
  sku_name                          = "StandardV2"
  sku_capacity                      = 2
  publisher_email                   = "gateway@example.test"
  publisher_name                    = "Gateway tests"
  apim_network_type                 = "None"
  is_apim_v2                        = true
  apim_subnet_id                    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/apim"
  pe_subnet_id                      = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test/subnets/pe"
  vnet_id                           = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/virtualNetworks/test"
  apim_v2_use_private_endpoint      = true
  apim_v2_public_network_access     = false
  apim_v2_outbound_vnet_integration = true
  managed_identity_id               = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.ManagedIdentity/userAssignedIdentities/test"
  managed_identity_client_id        = "00000000-0000-0000-0000-000000000002"
  eventhub_namespace_name           = "test"
  eventhub_endpoint_uri             = "https://test.servicebus.windows.net"
  cosmos_db_endpoint                = "https://test.documents.azure.com:443/"
  pii_service_endpoint              = ""
  content_safety_endpoint           = ""
  enable_pii_redaction              = false
  enable_content_safety             = false
  enable_redis_cache                = false
  entra_auth_enabled                = true
  entra_tenant_id                   = "00000000-0000-0000-0000-000000000003"
  entra_client_id                   = "00000000-0000-0000-0000-000000000004"
  entra_audience                    = "api://test"
  log_analytics_id                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
  log_verbosity                     = "information"
  log_body_bytes                    = 0
  dns_zone_id_apim                  = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Network/privateDnsZones/privatelink.azure-api.net"
  app_insights_id                   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.Insights/components/test"
  app_insights_instrumentation_key  = "00000000-0000-0000-0000-000000000005"
  llm_backend_config = [{
    backend_id   = "foundry-dev-gpt-41-mini"
    backend_type = "azure-openai"
    endpoint     = "https://wu3-ai-foundry-dev.openai.azure.com/"
    auth_scheme  = "managedIdentity"
    auth_type    = "managed-identity"
    supported_models = [{
      name         = "gpt-4.1-mini"
      modelVersion = "2025-04-14"
      apiVersion   = "2024-10-21"
    }]
  }]
}

run "v2_private_inbound_and_outbound_model_routing" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/apim"
  }
  assert {
    condition = (
      azurerm_api_management.citadel.identity[0].type == "SystemAssigned, UserAssigned" &&
      azurerm_api_management.citadel.identity[0].identity_ids == toset([var.managed_identity_id])
    )
    error_message = "APIM must retain both identity types and the configured user-assigned identity without removing the existing system-assigned identity."
  }
  assert {
    condition = (
      azurerm_api_management.citadel.virtual_network_type == "External" &&
      azurerm_api_management.citadel.virtual_network_configuration[0].subnet_id == var.apim_subnet_id &&
      length(azurerm_private_endpoint.apim) == 1 &&
      azapi_update_resource.apim_public_network_access[0].body.properties.publicNetworkAccess == "Disabled"
    )
    error_message = "V2 outbound integration must use the dedicated subnet while preserving private ingress and disabled public access."
  }
  assert {
    condition = (
      length(azapi_resource.llm_backend) == 1 &&
      azapi_resource.llm_backend["foundry-dev-gpt-41-mini"].body.properties.url == var.llm_backend_config[0].endpoint &&
      azapi_resource.llm_backend["foundry-dev-gpt-41-mini"].body.properties.credentials.managedIdentity.clientId == var.managed_identity_client_id &&
      azapi_resource.llm_backend["foundry-dev-gpt-41-mini"].body.properties.credentials.managedIdentity.resource == "https://cognitiveservices.azure.com" &&
      azapi_resource.llm_backend["foundry-dev-gpt-41-mini"].body.properties.tls.validateCertificateName &&
      azapi_resource.llm_backend["foundry-dev-gpt-41-mini"].body.properties.tls.validateCertificateChain &&
      strcontains(azurerm_api_management_policy_fragment.set_backend_pools.value, "backendPools.Add(pool_0);") &&
      strcontains(azurerm_api_management_policy_fragment.set_backend_pools.value, "\"managed-identity\"") &&
      strcontains(azurerm_api_management_policy_fragment.set_backend_pools.value, "new JArray(\"gpt-4.1-mini\")") &&
      strcontains(azurerm_api_management_policy_fragment.metadata_config.value, "2024-10-21")
    )
    error_message = "The model route must include its endpoint, managed identity, TLS verification, deployment name and API version."
  }
}

run "v2_opt_out_preserves_existing_network_mode" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/apim"
  }
  variables {
    apim_v2_outbound_vnet_integration = false
    llm_backend_config                = []
  }
  assert {
    condition = (
      azurerm_api_management.citadel.virtual_network_type == "None" &&
      length(azurerm_api_management.citadel.virtual_network_configuration) == 0 &&
      length(azapi_resource.llm_backend) == 0 &&
      !strcontains(azurerm_api_management_policy_fragment.set_backend_pools.value, "backendPools.Add(")
    )
    error_message = "Opt-out must preserve the existing network mode and must not invent model backends."
  }
}

run "classic_injection_is_preserved" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/apim"
  }
  variables {
    sku_name                          = "Developer"
    sku_capacity                      = 1
    is_apim_v2                        = false
    apim_network_type                 = "Internal"
    apim_v2_outbound_vnet_integration = false
  }
  assert {
    condition = (
      azurerm_api_management.citadel.virtual_network_type == "Internal" &&
      azurerm_api_management.citadel.virtual_network_configuration[0].subnet_id == var.apim_subnet_id &&
      length(azurerm_private_endpoint.apim) == 0
    )
    error_message = "Classic APIM injection must retain its selected network mode."
  }
}

run "reject_v2_integration_on_classic_sku" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/apim"
  }
  variables {
    sku_name     = "Developer"
    sku_capacity = 1
    is_apim_v2   = false
  }
  expect_failures = [azurerm_api_management.citadel]
}
