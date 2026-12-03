mock_provider "azurerm" {}
mock_provider "azurerm" {
  alias = "foundry"
}
mock_provider "azurerm" {
  alias = "enterprise_dns"
}

override_module {
  target = module.ai_gateway_landing_zone
  outputs = {
    apim_managed_identity_principal_id = "22222222-2222-2222-2222-222222222222"
    resource_group_name                = "WU3-AI-GATEWAY-DEV-RG"
    apim_gateway_url                   = "https://gateway.example.test"
    apim_name                          = "gateway"
    key_vault_uri                      = "https://gateway.vault.azure.net/"
    vnet_id                            = "/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/gateway/providers/Microsoft.Network/virtualNetworks/gateway"
  }
}

run "dev_dns_resolver_rule" {
  command = plan

  assert {
    condition = (
      var.apim_v2_outbound_vnet_integration &&
      var.dns_servers == tolist(["10.60.240.161", "10.70.240.161"]) &&
      length(var.extra_llm_backends) == 1 &&
      var.extra_llm_backends[0].endpoint == "https://wu3-ai-foundry-dev.openai.azure.com/" &&
      var.extra_llm_backends[0].auth_scheme == "managedIdentity" &&
      var.extra_llm_backends[0].supported_models[0].name == "gpt-4.1-mini"
    )
    error_message = "Dev must enable outbound integration, enterprise DNS and the declared Foundry model route."
  }

  assert {
    condition = (
      var.custom_nsg_security_rules["dns_out"].destination_address_prefix == null &&
      var.custom_nsg_security_rules["dns_out"].destination_address_prefixes == toset(["10.60.240.161/32", "10.70.240.161", "10.60.4.68/32"]) &&
      var.custom_nsg_security_rules["dns_out"].destination_port_range == "53" &&
      var.custom_nsg_security_rules["dns_out"].direction == "Outbound" &&
      var.custom_nsg_security_rules["dns_out"].access == "Allow"
    )
    error_message = "Dev DNS must use the plural destination selector for exactly the two configured resolvers on outbound port 53."
  }
}
