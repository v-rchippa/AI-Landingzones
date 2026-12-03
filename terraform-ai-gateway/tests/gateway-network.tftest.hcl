mock_provider "azurerm" {}

variables {
  resource_group_name               = "test"
  location                          = "westus3"
  tags                              = {}
  use_existing_vnet                 = false
  existing_vnet_rg                  = ""
  vnet_name                         = "test"
  vnet_address_prefix               = "10.63.0.0/18"
  dns_servers                       = ["10.60.240.161", "10.70.240.161"]
  apim_subnet_name                  = "apim"
  apim_subnet_prefix                = "10.63.0.0/23"
  pe_subnet_name                    = "pe"
  pe_subnet_prefix                  = "10.63.16.0/20"
  logic_app_subnet_name             = "logic"
  logic_app_subnet_prefix           = "10.63.2.0/23"
  enable_agent_subnet               = false
  agent_subnet_name                 = ""
  agent_subnet_prefix               = ""
  apim_network_type                 = "None"
  is_apim_vnet                      = false
  apim_v2_outbound_vnet_integration = true
  create_dns_zones                  = false
  dns_zone_rg                       = ""
  dns_subscription_id               = ""
  existing_private_dns_zones        = {}
}

run "v2_delegation_dns_and_key_vault_egress" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/networking"
  }
  assert {
    condition = (
      azurerm_virtual_network.citadel[0].dns_servers == tolist(["10.60.240.161", "10.70.240.161"]) &&
      azurerm_subnet.apim[0].delegation[0].service_delegation[0].name == "Microsoft.Web/serverFarms" &&
      one([for rule in azurerm_network_security_group.apim[0].security_rule : rule.destination_port_range if rule.name == "AllowKeyVault"]) == "443" &&
      length(azurerm_subnet_route_table_association.apim) == 0
    )
    error_message = "V2 integration needs enterprise DNS, Web/serverFarms delegation and Key Vault egress, without changing customer hub routing."
  }
}

run "network_opt_out" {
  command = plan
  module {
    source = "./modules/terraform-ai-gateway-landing-zone/modules/networking"
  }
  variables {
    apim_v2_outbound_vnet_integration = false
    dns_servers                       = []
  }
  assert {
    condition = (
      length(azurerm_subnet.apim[0].delegation) == 0 &&
      length([for rule in azurerm_network_security_group.apim[0].security_rule : rule if rule.name == "AllowKeyVault"]) == 0
    )
    error_message = "Opt-out must not add v2 delegation or dependency egress."
  }
}
