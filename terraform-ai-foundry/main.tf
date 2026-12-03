locals {
  required_tags = {
    Environment = var.environment
    ManagedBy   = "Terraform"
    Workload    = "AI-Foundry"
  }

  tags = merge(local.required_tags, var.tags)

  projects = {
    for key, project in var.projects : key => merge(project, {
      cosmos_db_connection       = var.enable_cosmos_db ? project.cosmos_db_connection : {}
      ai_search_connection       = var.enable_ai_search ? project.ai_search_connection : {}
      key_vault_connection       = var.enable_key_vault ? project.key_vault_connection : {}
      storage_account_connection = var.enable_storage_account ? project.storage_account_connection : {}
    })
  }

  required_private_dns_zones = merge(
    {
      ai_foundry_openai_zone             = "privatelink.openai.azure.com"
      ai_foundry_ai_services_zone        = "privatelink.services.ai.azure.com"
      ai_foundry_cognitive_services_zone = "privatelink.cognitiveservices.azure.com"
    },
    var.enable_ai_search ? { ai_search_zone = "privatelink.search.windows.net" } : {},
    var.enable_cosmos_db ? { cosmos_sql_zone = "privatelink.documents.azure.com" } : {},
    var.enable_key_vault ? { key_vault_zone = "privatelink.vaultcore.azure.net" } : {},
    var.enable_storage_account ? { storage_blob_zone = "privatelink.blob.core.windows.net" } : {},
  )
}

data "azurerm_private_dns_zone" "enterprise" {
  provider = azurerm.enterprise_dns
  for_each = local.required_private_dns_zones

  name                = each.value
  resource_group_name = var.enterprise_private_dns_resource_group_name
}

module "ai_foundry_landing_zone" {
  source = "./modules/terraform-azurerm-avm-ptn-aiml-landing-zone"

  location                   = var.location
  resource_group_name        = var.resource_group_name
  name_prefix                = var.name_prefix
  tags                       = local.tags
  enable_telemetry           = var.enable_telemetry
  flag_platform_landing_zone = false

  law_definition = {
    internet_ingestion_enabled = var.log_analytics_public_network_access_enabled
    internet_query_enabled     = var.log_analytics_public_network_access_enabled
  }

  private_dns_zones = {
    azure_policy_pe_zone_linking_enabled      = false
    existing_zones_resource_group_resource_id = "/subscriptions/${var.enterprise_private_dns_subscription_id}/resourceGroups/${var.enterprise_private_dns_resource_group_name}"
    existing_zone_resource_ids                = { for key, zone in data.azurerm_private_dns_zone.enterprise : key => zone.id }
    use_existing_zones                        = true
    manage_existing_zone_vnet_links           = false
  }

  vnet_definition = {
    name                       = var.vnet_name
    address_space              = [var.vnet_address_space]
    dns_servers                = var.dns_servers
    enable_diagnostic_settings = true
    subnets = {
      AzureBastionSubnet = {
        enabled = false
      }
      AzureFirewallSubnet = {
        enabled = false
      }
      JumpboxSubnet = {
        enabled        = var.jump_vm != null
        name           = var.jump_vm == null ? null : var.jump_vm.subnet_name
        address_prefix = var.jump_vm == null ? null : var.jump_vm.subnet_address_prefix
      }
      AppGatewaySubnet = {
        enabled = false
      }
      APIMSubnet = {
        enabled = false
      }
      AIFoundrySubnet = {
        enabled        = var.enable_agent_network_injection
        name           = var.agent_subnet_name
        address_prefix = var.agent_subnet_address_prefix
      }
      DevOpsBuildSubnet = {
        enabled = false
      }
      ContainerAppEnvironmentSubnet = {
        enabled = false
      }
      PrivateEndpointSubnet = {
        enabled        = true
        name           = var.private_endpoint_subnet_name
        address_prefix = var.private_endpoint_subnet_address_prefix
      }
    }
  }

  nsgs_definition = {
    security_rules = var.nsg_security_rules
  }

  ai_foundry_definition = {
    create_byor      = true
    purge_on_destroy = false
    ai_foundry = {
      name                       = var.foundry_name
      disable_local_auth         = true
      create_ai_agent_service    = var.enable_agent_network_injection
      allow_project_management   = true
      enable_diagnostic_settings = true
      sku                        = var.ai_foundry_sku
      tags                       = local.tags
    }
    ai_model_deployments = var.model_deployments
    ai_projects          = local.projects
    ai_search_definition = var.enable_ai_search ? {
      primary = {
        name                         = var.ai_search_name
        local_authentication_enabled = false
        replica_count                = var.ai_search_replica_count
        partition_count              = var.ai_search_partition_count
        sku                          = var.ai_search_sku
        semantic_search_sku          = var.ai_search_semantic_search_sku
        semantic_search_enabled      = true
        tags                         = local.tags
      }
    } : {}
    cosmosdb_definition = var.enable_cosmos_db ? {
      primary = {
        name                          = var.cosmos_db_name
        public_network_access_enabled = false
        local_authentication_disabled = true
        automatic_failover_enabled    = true
        consistency_policy = {
          consistency_level = "Session"
        }
        backup = {
          type               = var.cosmos_db_backup_type
          tier               = var.cosmos_db_backup_tier
          storage_redundancy = var.cosmos_db_backup_storage_redundancy
        }
        capacity = {
          total_throughput_limit = var.cosmos_db_total_throughput_limit
        }
        tags = local.tags
      }
    } : {}
    key_vault_definition = var.enable_key_vault ? {
      primary = {
        name = var.key_vault_name
        sku  = var.key_vault_sku
        tags = local.tags
      }
    } : {}
    storage_account_definition = var.enable_storage_account ? {
      primary = {
        name                      = var.storage_account_name
        account_kind              = var.storage_account_kind
        account_tier              = var.storage_account_tier
        account_replication_type  = var.storage_account_replication_type
        access_tier               = var.storage_account_access_tier
        shared_access_key_enabled = false
        endpoints = {
          blob = {
            type = "blob"
          }
        }
        tags = local.tags
      }
    } : {}
  }

  apim_definition = {
    deploy          = false
    publisher_email = var.apim_placeholder_publisher_email
    publisher_name  = "Not deployed by the AI Foundry repository"
  }

  app_gateway_definition = {
    deploy                = false
    backend_address_pools = {}
    backend_http_settings = {}
    frontend_ports        = {}
    http_listeners        = {}
    request_routing_rules = {}
  }

  bastion_definition = {
    deploy = false
  }

  firewall_definition = {
    deploy           = false
    retain_public_ip = var.retain_firewall_public_ip
  }

  buildvm_definition = {
    deploy = false
  }

  jumpvm_definition = {
    deploy = false
  }

  container_app_environment_definition = {
    deploy = false
  }

  genai_app_configuration_definition = {
    deploy = false
  }

  genai_container_registry_definition = {
    deploy = false
  }

  genai_cosmosdb_definition = {
    deploy = false
  }

  genai_key_vault_definition = {
    deploy = false
  }

  genai_storage_account_definition = {
    deploy = false
  }

  ks_ai_search_definition = {
    deploy = false
  }

  ks_bing_grounding_definition = {
    deploy = false
  }
}
