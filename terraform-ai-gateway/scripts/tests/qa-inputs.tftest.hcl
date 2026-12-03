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
    resource_group_name                = "WU3-AI-GATEWAY-QA-RG"
    apim_gateway_url                   = "https://gateway.example.test"
    apim_name                          = "gateway"
    key_vault_uri                      = "https://gateway.vault.azure.net/"
    vnet_id                            = "/subscriptions/12d9ee51-5965-4008-ae4c-04c12d5ca813/resourceGroups/WU3-AI-GATEWAY-QA-RG/providers/Microsoft.Network/virtualNetworks/wu3-vnet-ai-gateway-qa"
  }
}

run "qa_target_and_private_apim" {
  command = plan
  assert {
    condition = (
      var.subscription_id == "12d9ee51-5965-4008-ae4c-04c12d5ca813" &&
      var.environment_name == "ai-gateway-qa" && var.location == "westus3" &&
      var.vnet_address_prefix == "10.64.0.0/18" &&
      var.apim_subnet_prefix == "10.64.0.0/23" &&
      var.logic_app_subnet_prefix == "10.64.2.0/23" &&
      var.private_endpoint_subnet_prefix == "10.64.16.0/20" &&
      var.apim_sku == "StandardV2" && var.apim_sku_units == 2 &&
      var.apim_v2_outbound_vnet_integration && var.apim_v2_use_private_endpoint &&
      !var.apim_v2_public_network_access && var.apim_network_type == "None"
    )
    error_message = "QA needs its own allocations and West US 3-compatible private APIM."
  }
  assert {
    condition     = var.dns_servers == tolist(["10.60.240.161", "10.70.240.161"]) && !var.enable_logic_app_code_deploy
    error_message = "QA must use corporate DNS and defer workflow publication until customer networking, DNS resolution and storage access are verified."
  }
  assert {
    condition = (
      !var.kv_public_network_access_enabled && var.kv_auto_detect_deployer_ip &&
      length(var.kv_deployer_ip_rules) == 0 &&
      var.entra_auth_enabled && var.enable_jwt_auth && var.enable_entra_id_setup &&
      var.custom_nsg_security_rules["dns_out"].destination_address_prefixes == toset(["10.60.240.161/32", "10.70.240.161/32", "10.60.4.68/32"]) &&
      var.custom_nsg_security_rules["ai_intra_out"].destination_address_prefixes == toset(["10.64.0.0/18", "10.64.64.0/18"])
    )
    error_message = "QA must retain authentication, Key Vault runner-IP bootstrap with deny-by-default firewall rules, and QA-only network rules."
  }
}

run "qa_approved_jump_hosts_and_platform_https" {
  command = plan
  assert {
    condition = (
      var.custom_nsg_security_rules["jumphosts_in"].priority == 200 &&
      var.custom_nsg_security_rules["jumphosts_in"].direction == "Inbound" &&
      var.custom_nsg_security_rules["jumphosts_in"].access == "Allow" &&
      var.custom_nsg_security_rules["jumphosts_in"].protocol == "*" &&
      var.custom_nsg_security_rules["jumphosts_in"].source_port_range == "*" &&
      var.custom_nsg_security_rules["jumphosts_in"].destination_port_range == "*" &&
      toset(var.custom_nsg_security_rules["jumphosts_in"].source_address_prefixes) == toset(["10.60.2.8/32", "10.60.2.9/32"]) &&
      var.custom_nsg_security_rules["jumphosts_in"].destination_address_prefix == "10.64.0.0/17" &&
      var.custom_nsg_security_rules["deny_private_in"].priority == 4000 &&
      var.custom_nsg_security_rules["deny_private_in"].access == "Deny"
    )
    error_message = "QA must allow only the two approved jump-host sources on the temporary testing rule before retaining the private-source deny."
  }
  assert {
    condition = alltrue([
      for index, tag in [
        "AzureActiveDirectory", "AzureResourceManager", "AzureMonitor", "AzureKeyVault",
        "MicrosoftContainerRegistry", "AzureFrontDoor.FirstParty", "AzureConnectors"
        ] : length([
          for rule in values(var.custom_nsg_security_rules) : rule
          if rule.direction == "Outbound" && rule.access == "Allow" &&
          rule.protocol == "Tcp" && rule.destination_port_range == "443" &&
          rule.source_address_prefix == "10.64.0.0/17" &&
          rule.destination_address_prefix == tag && rule.priority == 220 + index
      ]) == 1
    ])
    error_message = "QA must include exactly one explicit HTTPS rule per approved Azure service tag, using QA source ranges and priorities 220-226."
  }
}

run "qa_dependencies_and_governance" {
  command = plan
  assert {
    condition = (
      var.external_foundry_subscription_id == "0e5a15d9-c1bb-4c19-97fb-7305e337f188" &&
      var.external_foundry_endpoint == "https://wu3-ai-foundry-qa.services.ai.azure.com/" &&
      var.external_foundry_resource_ids == toset(["/subscriptions/0e5a15d9-c1bb-4c19-97fb-7305e337f188/resourceGroups/WU3-AI-FOUNDRY-QA-RG/providers/Microsoft.CognitiveServices/accounts/wu3-ai-foundry-qa"]) &&
      length(var.extra_llm_backends) == 0 && !var.enable_embeddings_backend &&
      var.api_center_sku == "Standard" && var.apic_location == "eastus2" &&
      var.eventhub_capacity_units == 2 && var.eventhub_partition_count == 4 &&
      var.redis_sku_name == "Balanced_B10" && var.redis_sku_capacity == 2 &&
      var.logic_app_sku_size == "WS1" && var.log_analytics_retention_days == 90 &&
      var.log_analytics_name == "wu3-ai-gateway-law-qa"
    )
    error_message = "QA must use its own Foundry endpoint, omit unapproved models, and retain the approved service baseline/region exception."
  }

  assert {
    condition = (
      var.tags.Environment == "QA" && var.tags.Criticality == "Medium" &&
      var.tags.CostCode == "001.80173.801056.883210" &&
      var.tags.Owner == "Candy Lau Pindrik" && var.tags.Department == "Data Office" &&
      var.tags.Team == "Unassigned-PendingCustomerConfirmation" && var.tags.DataClass == "Confidential"
    )
    error_message = "QA must retain its approved shared/backend governance tags."
  }
}

run "qa_workflow_publication_requires_runtime_evidence" {
  command = plan
  variables {
    enable_logic_app_code_deploy            = true
    logic_app_runtime_connectivity_verified = false
  }
  expect_failures = [var.enable_logic_app_code_deploy]
}

run "qa_private_storage_requires_runtime_evidence" {
  command = plan
  variables {
    logic_app_storage_public_network_access_enabled = false
    logic_app_runtime_connectivity_verified         = false
  }
  expect_failures = [var.logic_app_storage_public_network_access_enabled]
}

run "qa_verified_workflow_and_private_storage_inputs" {
  command = plan
  variables {
    enable_logic_app_code_deploy                    = true
    logic_app_runtime_connectivity_verified         = true
    logic_app_storage_public_network_access_enabled = false
  }
  assert {
    condition = (
      var.enable_logic_app_code_deploy &&
      var.logic_app_runtime_connectivity_verified &&
      !var.logic_app_storage_public_network_access_enabled
    )
    error_message = "Verified QA activation must permit private runtime storage without changing baseline QA inputs."
  }
}

run "dev_workflow_publication_behavior_preserved" {
  command = plan
  variables {
    environment_name                        = "ai-gateway-dev"
    enable_logic_app_code_deploy            = true
    logic_app_runtime_connectivity_verified = false
  }
  assert {
    condition     = var.enable_logic_app_code_deploy && var.logic_app_storage_public_network_access_enabled
    error_message = "The QA publication gate must preserve existing non-QA publication and public-storage defaults."
  }
}
