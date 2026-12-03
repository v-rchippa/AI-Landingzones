variable "subscription_id" {
  description = "AI Foundry workload subscription ID."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.subscription_id))
    error_message = "subscription_id must be an Azure subscription GUID."
  }
}

variable "environment" {
  description = "Deployment environment."
  type        = string

  validation {
    condition     = contains(["dev", "qa", "prod"], var.environment)
    error_message = "environment must be dev, qa, or prod."
  }
}

variable "location" {
  description = "Primary Azure region. West US 3 is the customer-approved region; validate service and model capacity before apply."
  type        = string
  default     = "westus3"
}

variable "resource_group_name" {
  description = "Resource group created by the AVM pattern."
  type        = string
}

variable "name_prefix" {
  description = "Lowercase alphanumeric prefix, at most 10 characters, used by the AVM naming logic."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{1,10}$", var.name_prefix))
    error_message = "name_prefix must be 1-10 lowercase alphanumeric characters."
  }
}

variable "vnet_name" {
  description = "Foundry spoke VNet name."
  type        = string
}

variable "vnet_address_space" {
  description = "Foundry VNet address space approved in the architecture notes."
  type        = string
  default     = "10.63.64.0/18"

  validation {
    condition     = can(cidrhost(var.vnet_address_space, 0))
    error_message = "vnet_address_space must be valid CIDR notation."
  }
}

variable "agent_subnet_name" {
  description = "Subnet delegated to Microsoft.App/environments for Foundry agent network injection."
  type        = string
}

variable "agent_subnet_address_prefix" {
  description = "Larger Foundry agent subnet retained for long-term agent growth."
  type        = string
  default     = "10.63.64.0/20"
}

variable "private_endpoint_subnet_name" {
  description = "Subnet for private endpoints used by Foundry and its dependent services."
  type        = string
}

variable "private_endpoint_subnet_address_prefix" {
  description = "Private endpoint subnet sized for multiple endpoints per service and future growth."
  type        = string
  default     = "10.63.80.0/22"
}

variable "dns_servers" {
  description = "Customer DNS resolver IPs. Leave empty to use Azure-provided DNS until enterprise resolver details are approved."
  type        = set(string)
  default     = []
}

variable "jump_vm" {
  description = "Optional Dev-only private Linux validation VM. Null disables the VM, NIC NSG and JumpboxSubnet. Access is through Azure Run Command, not inbound SSH."
  type = object({
    name                  = string
    subnet_name           = string
    subnet_address_prefix = string
    sku                   = optional(string, "Standard_B2s_v2")
  })
  default = null

  validation {
    condition     = var.jump_vm == null ? true : var.environment == "dev"
    error_message = "The temporary validation jump VM is supported only in Dev; set jump_vm = null in Production."
  }

  validation {
    condition = var.jump_vm == null ? true : try(
      can(regex("^[A-Za-z][A-Za-z0-9-]{0,62}[A-Za-z0-9]$", var.jump_vm.name)) &&
      can(regex("^[A-Za-z0-9][A-Za-z0-9_.-]{0,79}$", var.jump_vm.subnet_name)) &&
      can(regex("[A-Za-z0-9_]$", var.jump_vm.subnet_name)) &&
      trimspace(var.jump_vm.sku) != "" &&
      !contains(concat(
        [lower(var.agent_subnet_name), lower(var.private_endpoint_subnet_name)],
        var.p3_hosting_subnets == null ? [] : [
          lower(var.p3_hosting_subnets.ingestion.name),
          lower(var.p3_hosting_subnets.processing.name)
        ]
      ), lower(var.jump_vm.subnet_name)), false
    )
    error_message = "Supply a valid Linux VM name, a distinct Azure subnet name and a non-empty VM SKU."
  }

  validation {
    condition = var.jump_vm == null ? true : try(
      can(cidrnetmask(var.jump_vm.subnet_address_prefix)) &&
      cidrhost(var.jump_vm.subnet_address_prefix, 0) == split("/", var.jump_vm.subnet_address_prefix)[0] &&
      tostring(tonumber(split("/", var.jump_vm.subnet_address_prefix)[1])) == split("/", var.jump_vm.subnet_address_prefix)[1] &&
      tonumber(split("/", var.jump_vm.subnet_address_prefix)[1]) <= 29 &&
      tonumber(split("/", var.jump_vm.subnet_address_prefix)[1]) >= tonumber(split("/", var.vnet_address_space)[1]) &&
      cidrhost("${cidrhost(var.jump_vm.subnet_address_prefix, 0)}/${split("/", var.vnet_address_space)[1]}", 0) == cidrhost(var.vnet_address_space, 0), false
    )
    error_message = "The jump VM subnet must be a canonical IPv4 CIDR, /29 or larger, wholly inside the Foundry VNet."
  }

  validation {
    condition = var.jump_vm == null ? true : try(alltrue([
      for prefix in concat(
        [var.agent_subnet_address_prefix, var.private_endpoint_subnet_address_prefix],
        var.p3_hosting_subnets == null ? [] : [
          var.p3_hosting_subnets.ingestion.address_prefix,
          var.p3_hosting_subnets.processing.address_prefix
        ]
      ) :
      cidrhost(
        "${cidrhost(var.jump_vm.subnet_address_prefix, 0)}/${min(tonumber(split("/", var.jump_vm.subnet_address_prefix)[1]), tonumber(split("/", prefix)[1]))}",
        0
        ) != cidrhost(
        "${cidrhost(prefix, 0)}/${min(tonumber(split("/", var.jump_vm.subnet_address_prefix)[1]), tonumber(split("/", prefix)[1]))}",
        0
      )
    ]), false)
    error_message = "The jump VM subnet must not overlap the agent, private endpoint or P3 hosting subnet allocations."
  }
}

variable "enterprise_private_dns_subscription_id" {
  description = "Subscription ID containing the enterprise hub Private DNS zones."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.enterprise_private_dns_subscription_id)) && var.enterprise_private_dns_subscription_id != "00000000-0000-0000-0000-000000000000"
    error_message = "enterprise_private_dns_subscription_id must be a non-zero Azure subscription GUID."
  }
}

variable "enterprise_private_dns_resource_group_name" {
  description = "Resource group containing the enterprise hub Private DNS zones."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.enterprise_private_dns_resource_group_name) != ""
    error_message = "enterprise_private_dns_resource_group_name must not be empty."
  }
}

variable "foundry_name" {
  description = "Globally unique Foundry account name."
  type        = string
}

variable "ai_foundry_sku" {
  description = "Azure AI Foundry account SKU. S0 is the standard production-capable SKU for Foundry accounts."
  type        = string
  default     = "S0"
}

variable "enable_agent_network_injection" {
  description = "Creates the delegated agent subnet and enables Foundry agent network injection for private workload connectivity."
  type        = bool
  default     = true
}

variable "ai_search_name" {
  description = "Globally unique Azure AI Search service name."
  type        = string
}

variable "enable_ai_search" {
  description = "Deploy the Azure AI Search service used by Foundry projects for search and knowledge workloads."
  type        = bool
  default     = true
}

variable "ai_search_sku" {
  description = "Azure AI Search SKU. Use standard for semantic search and production-like Dev/Test validation."
  type        = string
  default     = "standard"
}

variable "ai_search_semantic_search_sku" {
  description = "Semantic Search SKU for Azure AI Search. Use standard when semantic ranking is required."
  type        = string
  default     = "standard"
}

variable "cosmos_db_name" {
  description = "Globally unique Cosmos DB account name."
  type        = string
}

variable "enable_cosmos_db" {
  description = "Deploy the Cosmos DB account used by Foundry project connections. Disable only when projects use approved existing Cosmos connections."
  type        = bool
  default     = true
}

variable "cosmos_db_total_throughput_limit" {
  description = "Cosmos DB total throughput limit. -1 allows account-level default behavior."
  type        = number
  default     = -1
}

variable "cosmos_db_backup_type" {
  description = "Cosmos DB backup type. Periodic is cost-conscious; Continuous supports point-in-time restore where supported."
  type        = string
  default     = "Periodic"
}

variable "cosmos_db_backup_tier" {
  description = "Optional Cosmos DB continuous backup tier. Leave null for Periodic backups."
  type        = string
  default     = null
}

variable "cosmos_db_backup_storage_redundancy" {
  description = "Backup storage redundancy. Geo is resilient; Local is lower cost."
  type        = string
  default     = "Geo"
}

variable "key_vault_name" {
  description = "Globally unique Key Vault name."
  type        = string
}

variable "enable_key_vault" {
  description = "Deploy the Key Vault used by Foundry project connections. Disable only when projects use approved existing Key Vault connections."
  type        = bool
  default     = true
}

variable "key_vault_sku" {
  description = "Key Vault SKU. Use standard unless HSM-backed/premium key features are required."
  type        = string
  default     = "standard"
}

variable "storage_account_name" {
  description = "Globally unique storage account name using lowercase letters and digits only."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "storage_account_name must be 3-24 lowercase alphanumeric characters."
  }
}

variable "enable_storage_account" {
  description = "Deploy the Storage Account used by Foundry project connections. Disable only when projects use approved existing Storage connections."
  type        = bool
  default     = true
}

variable "storage_account_kind" {
  description = "Storage account kind. StorageV2 is recommended for modern blob/file capabilities."
  type        = string
  default     = "StorageV2"
}

variable "storage_account_tier" {
  description = "Storage account performance tier. Standard is cost-effective for general workloads; Premium is for low-latency specialized storage."
  type        = string
  default     = "Standard"
}

variable "storage_account_replication_type" {
  description = "Storage replication type. ZRS is recommended for zone resilience in supported regions."
  type        = string
  default     = "ZRS"
}

variable "storage_account_access_tier" {
  description = "Storage access tier. Hot is best for active artifacts; Cool can reduce cost for infrequent access."
  type        = string
  default     = "Hot"
}

variable "projects" {
  description = "Foundry projects. Connections may refer to the primary BYOR map keys created by this root."
  type = map(object({
    name                       = string
    display_name               = string
    description                = string
    sku                        = optional(string, "S0")
    create_project_connections = optional(bool, true)
    cosmos_db_connection = optional(object({
      existing_resource_id = optional(string)
      new_resource_map_key = optional(string)
    }), { new_resource_map_key = "primary" })
    ai_search_connection = optional(object({
      existing_resource_id = optional(string)
      new_resource_map_key = optional(string)
    }), { new_resource_map_key = "primary" })
    key_vault_connection = optional(object({
      existing_resource_id = optional(string)
      new_resource_map_key = optional(string)
    }), { new_resource_map_key = "primary" })
    storage_account_connection = optional(object({
      existing_resource_id = optional(string)
      new_resource_map_key = optional(string)
    }), { new_resource_map_key = "primary" })
  }))
}

variable "model_deployments" {
  description = "Model deployments approved after regional capacity and quota validation. Empty by default."
  type = map(object({
    name                   = string
    rai_policy_name        = optional(string, "Microsoft.DefaultV2")
    version_upgrade_option = optional(string, "OnceNewDefaultVersionAvailable")
    model = object({
      format  = string
      name    = string
      version = string
    })
    scale = object({
      capacity = optional(number)
      family   = optional(string)
      size     = optional(string)
      tier     = optional(string)
      type     = string
    })
  }))
  default = {}
}

variable "ai_search_replica_count" {
  description = "AI Search replicas. Default (2) is sized for Dev/Test; production environments should override to at least 3 for query and indexing availability (see environments/prod/terraform.tfvars)."
  type        = number
  default     = 2
}

variable "ai_search_partition_count" {
  description = "AI Search partition count."
  type        = number
  default     = 1
}

variable "tags" {
  description = "Customer governance tags merged with required workload tags."
  type        = map(string)

  validation {
    condition     = alltrue([for key in ["Owner", "Department", "CostCode", "Description"] : contains(keys(var.tags), key) && trimspace(var.tags[key]) != ""])
    error_message = "tags must include non-empty Owner, Department, CostCode, and Description values (customer-confirmed governance tags)."
  }
}

variable "enable_telemetry" {
  description = "Enable AVM module telemetry."
  type        = bool
  default     = true
}

variable "log_analytics_public_network_access_enabled" {
  description = "Allow public ingestion and queries on the landing-zone Log Analytics workspace."
  type        = bool
  default     = false
}

variable "retain_firewall_public_ip" {
  description = "Keep the existing local firewall public IP managed even when the firewall is disabled."
  type        = bool
  default     = false
}

variable "apim_placeholder_publisher_email" {
  description = "Syntactically valid placeholder required by the AVM APIM input type; APIM deployment is disabled."
  type        = string
  default     = "noreply@example.invalid"
}

variable "nsg_security_rules" {
  description = "Extra rules for the landing zone NSG, merged over the module's base rules by map key. Use key rule01 to replace the module's Allow-RFC-1918-Any rule. Empty keeps the module defaults."
  type = map(object({
    name                         = string
    priority                     = number
    direction                    = string
    access                       = string
    protocol                     = string
    description                  = optional(string)
    source_port_range            = optional(string)
    destination_port_range       = optional(string)
    destination_port_ranges      = optional(set(string))
    source_address_prefix        = optional(string)
    source_address_prefixes      = optional(set(string))
    destination_address_prefix   = optional(string)
    destination_address_prefixes = optional(set(string))
  }))
  default = {}
}
