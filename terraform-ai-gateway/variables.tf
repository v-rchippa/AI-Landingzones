variable "subscription_id" {
  description = "Azure subscription ID for the AI Gateway deployment."
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.subscription_id)) && var.subscription_id != "00000000-0000-0000-0000-000000000000"
    error_message = "subscription_id must be a non-zero Azure subscription GUID."
  }
}

variable "environment_name" {
  description = "Environment name used for resource naming."
  type        = string
  default     = "citadel-dev"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.environment_name))
    error_message = "environment_name must contain 3-24 lowercase letters, numbers, or hyphens."
  }
}

variable "location" {
  description = "Primary Azure region for the deployment."
  type        = string
  default     = "eastus"
}

variable "resource_group_name" {
  description = "Resource group name. Leave empty to use the upstream generated name."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Customer tags applied to the landing-zone resources."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for key in ["Owner", "Department", "CostCode", "Description"] : contains(keys(var.tags), key) && trimspace(var.tags[key]) != ""])
    error_message = "tags must include non-empty Owner, Department, CostCode, and Description values (customer-confirmed governance tags)."
  }
}

variable "apim_publisher_email" {
  description = "API Management publisher email."
  type        = string
}

variable "apim_publisher_name" {
  description = "API Management publisher name."
  type        = string
  default     = "Swinerton AI Platform"
}

variable "use_existing_resource_group" {
  description = "If true, import an existing resource group instead of creating a new one."
  type        = bool
  default     = false
}
variable "purge_soft_delete_on_destroy" {
  description = "If true, purge soft-deleted resources on destroy"
  type        = bool
  default     = false
}
variable "vnet_name" {
  description = "VNet name (existing or new)"
  type        = string
  default     = ""
}
variable "use_existing_vnet" {
  description = "Use an existing VNet instead of creating a new one"
  type        = bool
  default     = false
}
variable "existing_vnet_rg" {
  description = "Resource group containing the existing VNet. Required when use_existing_vnet = true; ignored otherwise."
  type        = string
  default     = ""
}
variable "vnet_address_prefix" {
  description = "Address prefix for new VNet"
  type        = string
  default     = "10.170.0.0/24"
}
variable "apim_subnet_name" {
  description = "APIM subnet name"
  type        = string
  default     = "snet-citadel-apim"
}
variable "apim_subnet_prefix" {
  description = "APIM subnet address prefix (for new VNet)"
  type        = string
  default     = "10.170.0.0/26"
}
variable "private_endpoint_subnet_name" {
  description = "Private endpoint subnet name"
  type        = string
  default     = "snet-citadel-pe"
}
variable "private_endpoint_subnet_prefix" {
  description = "Private endpoint subnet address prefix (for new VNet)"
  type        = string
  default     = "10.170.0.64/26"
}
variable "logic_app_subnet_name" {
  description = "Logic App / Function App subnet name"
  type        = string
  default     = "snet-citadel-functions"
}
variable "logic_app_subnet_prefix" {
  description = "Logic App subnet address prefix (for new VNet)"
  type        = string
  default     = "10.170.0.128/26"
}
variable "enable_agent_subnet" {
  description = "Create a dedicated subnet for Foundry agent network injection."
  type        = bool
  default     = true
}
variable "foundry_network_injection_enabled" {
  description = "Enable Foundry agent network injection for private workload connectivity."
  type        = bool
  default     = true
}
variable "use_enterprise_private_dns" {
  description = "If true (default), link to Private DNS zones that already exist in the enterprise hub subscription/resource group (hub-attached mode). If false, no enterprise lookup is performed and this landing zone creates and manages its own Private DNS zones locally (standalone mode) - requires dns_zone_rg to also be left empty."
  type        = bool
  default     = true
}
variable "enterprise_private_dns_subscription_id" {
  description = "Subscription ID containing the enterprise hub Private DNS zones. Required when use_enterprise_private_dns = true; leave empty for standalone mode."
  type        = string
  default     = ""

  validation {
    condition     = !var.use_enterprise_private_dns || (can(regex("^[0-9a-fA-F-]{36}$", var.enterprise_private_dns_subscription_id)) && var.enterprise_private_dns_subscription_id != "00000000-0000-0000-0000-000000000000")
    error_message = "enterprise_private_dns_subscription_id must be a non-zero Azure subscription GUID when use_enterprise_private_dns = true."
  }
}
variable "enterprise_private_dns_resource_group_name" {
  description = "Resource group containing the enterprise hub Private DNS zones. Required when use_enterprise_private_dns = true; leave empty for standalone mode."
  type        = string
  default     = ""

  validation {
    condition     = !var.use_enterprise_private_dns || trimspace(var.enterprise_private_dns_resource_group_name) != ""
    error_message = "enterprise_private_dns_resource_group_name must not be empty when use_enterprise_private_dns = true."
  }
}
variable "dns_zone_rg" {
  description = "Alternative existing-DNS-zone lookup performed by the Gateway's own networking module (instead of the root-level enterprise lookup above). Leave empty to use use_enterprise_private_dns/enterprise_private_dns_* instead, or to enable standalone (self-created) DNS zones when use_enterprise_private_dns = false."
  type        = string
  default     = ""
}
variable "dns_subscription_id" {
  description = "Subscription ID for dns_zone_rg, if different from the deployment subscription."
  type        = string
  default     = ""
}
variable "apim_service_name" {
  description = "API Management service name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "key_vault_name" {
  description = "Key Vault name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "cosmos_db_account_name" {
  description = "Cosmos DB account name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "eventhub_namespace_name" {
  description = "Event Hub namespace name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "log_analytics_name" {
  description = "Log Analytics workspace name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "redis_name" {
  description = "Azure Managed Redis (redisEnterprise) resource name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "api_center_name" {
  description = "API Center service name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "apic_location" {
  description = "Override region for API Center (APIC may not be available in every region). Leave empty to use var.location."
  type        = string
  default     = ""
}
variable "logic_app_name" {
  description = "Logic App (Standard) resource name. Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "logic_app_storage_account_name" {
  description = "Logic App runtime storage account name (lowercase letters/numbers only, 3-24 chars, globally unique). Leave empty for auto-generated."
  type        = string
  default     = ""
}
variable "apim_sku" {
  description = <<-EOT
    APIM SKU: Developer, StandardV2, Premium, PremiumV2.

    REGION AVAILABILITY (important — v2 SKUs are NOT globally available):

      - Developer / Premium (classic):
          Globally available in virtually all Azure public regions.

      - StandardV2 / PremiumV2 (stv2 platform):
          Available in a limited subset of regions. 
          Authoritative list (check before deploy):
          https://learn.microsoft.com/azure/api-management/api-management-region-availability
          az apim list-skus --location <region>

    If you hit `SkuNotSupportedInRegion` at apply time, either:
      (a) pick a supported region for `location`, or
      (b) fall back to `Premium` (classic)
  EOT
  type        = string
  default     = "StandardV2"

  validation {
    condition     = contains(["Developer", "StandardV2", "Premium", "PremiumV2"], var.apim_sku)
    error_message = "Must be Developer, StandardV2, Premium, or PremiumV2."
  }
}
variable "apim_sku_units" {
  description = "Number of APIM scale units"
  type        = number
  default     = 1
}
variable "apim_network_type" {
  description = "APIM network type: 'External', 'Internal', or 'None'"
  type        = string
  default     = "External"

  validation {
    condition     = contains(["External", "Internal", "None"], var.apim_network_type)
    error_message = "Must be External, Internal, or None."
  }
}
variable "apim_v2_use_private_endpoint" {
  description = "Enable private endpoint for APIM V2 SKUs"
  type        = bool
  default     = true
}
variable "apim_v2_outbound_vnet_integration" {
  description = "Enable outbound VNet integration for StandardV2/PremiumV2 using the dedicated APIM subnet."
  type        = bool
  default     = false

  validation {
    condition     = !var.apim_v2_outbound_vnet_integration || contains(["StandardV2", "PremiumV2"], var.apim_sku)
    error_message = "APIM v2 outbound integration requires StandardV2 or PremiumV2."
  }
}
variable "dns_servers" {
  description = "Custom DNS servers for a Terraform-created VNet. Empty preserves Azure-provided DNS; existing VNets remain owner-managed."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for ip in var.dns_servers : can(cidrhost("${ip}/32", 0))])
    error_message = "DNS servers must be IPv4 addresses without CIDR prefixes."
  }
}
variable "apim_v2_public_network_access" {
  description = "Allow public access for APIM V2 SKUs"
  type        = bool
  default     = true
}
variable "purge_protection_enabled" {
  description = "Enable purge protection on Key Vault (prevents permanent deletion)"
  type        = bool
  default     = true

}
variable "rbac_authorization_enabled" {
  description = "Enable RBAC authorization on Key Vault"
  type        = bool
  default     = true
}
variable "soft_delete_retention_days" {
  description = "Number of days to retain soft-deleted Key Vaults (1-90, default 7)"
  type        = number
  default     = 7

  validation {
    condition     = var.soft_delete_retention_days >= 1 && var.soft_delete_retention_days <= 90
    error_message = "Soft delete retention must be between 1 and 90 days."
  }
}
variable "network_acl_default_action" {
  description = "Default network access action for Key Vault (Allow or Deny)"
  type        = string
  default     = "Deny"

  validation {
    condition     = contains(["Allow", "Deny"], var.network_acl_default_action)
    error_message = "Default action must be Allow or Deny."
  }
}
variable "kv_public_network_access_enabled" {
  description = "Enable public network access to Key Vault (true or false)"
  type        = bool
  default     = false

  validation {
    condition     = !var.kv_public_network_access_enabled || !can(regex("-prod($|-)", var.environment_name))
    error_message = "kv_public_network_access_enabled must be false when environment_name identifies a production environment (contains \"-prod\"). Public Key Vault access is only acceptable for dev bootstrap convenience."
  }
}
variable "kv_auto_detect_deployer_ip" {
  description = <<-EOT
    When true, the current public IP of the machine running `terraform apply`
    is auto-detected (via https://api.ipify.org) and appended to
    `kv_deployer_ip_rules`. Convenient for local bootstrap from a developer
    laptop, but NOT recommended for CI runners with changing egress IPs.

    Default: false. Enable only when your runner IP is stable or for a
    one-shot bootstrap.
  EOT
  type        = bool
  default     = false
}
variable "kv_deployer_ip_rules" {
  description = <<-EOT
    Optional list of public IPs / CIDRs to add to the Key Vault
    `network_acls.ip_rules` allowlist. Use to let a CI runner or admin
    workstation perform data-plane operations (secret writes) when
    `network_acl_default_action = "Deny"`.

    Accepts single IPs ("203.0.113.4") or CIDRs ("203.0.113.0/24").
    Leave empty ([]) in production; populate only for bootstrap or from a
    stable NAT-gateway egress IP.

    NOTE: when this list is non-empty (or `kv_auto_detect_deployer_ip` is
    true), the Key Vault's `public_network_access_enabled` is automatically
    forced to `true` regardless of `kv_public_network_access_enabled`,
    because Azure ignores `ip_rules` when public access is fully disabled.
    Combined with `network_acl_default_action = "Deny"` the vault still
    only accepts traffic from the allowlisted IPs + private endpoints.
  EOT
  type        = list(string)
  default     = []
}
variable "create_apim_gateway_key_secret" {
  description = <<-EOT
    When true, a placeholder `apim-gateway-key` secret is written to Key Vault
    (value: "PLACEHOLDER-update-after-apim-deploy"). Default: false.

    Nothing in this Terraform stack reads the secret; it exists only for
    optional downstream tooling that pulls the APIM subscription key from KV
    directly. Notebook samples under
    `ai-hub-gateway-solution-accelerator-citadel-v1/validation/` fetch the
    real key via `az apim subscription show` instead, so this is safe to
    leave disabled.

    Enabling it requires KV data-plane write access from the deployer IP
    (see `kv_deployer_ip_rules` / `kv_auto_detect_deployer_ip`) and is the
    most common cause of 403 ForbiddenByFirewall errors on first apply.
  EOT
  type        = bool
  default     = false
}
variable "use_existing_log_analytics" {
  description = "Use an existing Log Analytics workspace"
  type        = bool
  default     = false
}
variable "existing_log_analytics_id" {
  description = "Resource ID of existing Log Analytics workspace"
  type        = string
  default     = ""
}
variable "create_app_insights_dashboards" {
  description = "Create Application Insights dashboards"
  type        = bool
  default     = true
}
variable "cosmos_db_public_access" {
  description = "Cosmos DB public network access: Enabled or Disabled"
  type        = string
  default     = "Disabled"
}
variable "cosmos_db_rus" {
  description = "Cosmos DB provisioned throughput (RU/s)"
  type        = number
  default     = 400
}
variable "eventhub_network_access" {
  description = "Event Hub public network access: Enabled or Disabled"
  type        = string
  default     = "Enabled"
}
variable "eventhub_capacity_units" {
  description = "Event Hub capacity units"
  type        = number
  default     = 1
}
variable "eventhub_partition_count" {
  description = "ai-usage partition count at creation; pii-usage remains at 2. Changes to existing Standard hubs require a reviewed replacement/migration."
  type        = number
  default     = 4
}
variable "enable_redis_cache" {
  description = "Deploy Azure Managed Redis for semantic caching"
  type        = bool
  default     = false
}
variable "redis_sku_name" {
  description = "Microsoft.Cache/redisEnterprise SKU name."
  type        = string
  default     = "Balanced_B10"
}
variable "redis_sku_capacity" {
  description = "Cluster capacity (used only for Enterprise_*/EnterpriseFlash_* SKUs)."
  type        = number
  default     = 2
}
variable "redis_public_network_access" {
  description = "Enabled or Disabled for Redis public network access."
  type        = string
  default     = "Disabled"
}
variable "ai_foundry_instances" {
  description = "List of AI Foundry instances to deploy"
  type = list(object({
    name                      = optional(string, "")
    location                  = string
    custom_subdomain          = optional(string, "")
    default_project_name      = optional(string, "citadel-governance-project")
    network_injection_enabled = optional(bool, true)
  }))
  default = [
    {
      location             = "eastus"
      default_project_name = "citadel-governance-project"
    }
  ]
}
variable "ai_foundry_models" {
  description = "List of models to deploy across AI Foundry instances"
  type = list(object({
    name             = string
    publisher        = optional(string, "OpenAI")
    version          = string
    sku              = optional(string, "GlobalStandard")
    capacity         = optional(number, 100)
    ai_service_index = optional(number, 0)
  }))
  default = [
    {
      name    = "gpt-4o"
      version = "2024-11-20"
    },
    {
      name    = "gpt-4o-mini"
      version = "2024-07-18"
    }
  ]
}
variable "ai_foundry_external_access" {
  description = "AI Foundry external network access"
  type        = bool
  default     = false
}
variable "llm_backend_config" {
  description = <<-EOT
    OPTIONAL — full override of APIM LLM backend configuration.

    Leave as `[]` (the default) to let the root module auto-derive backends
    from `enable_ai_foundry` + `ai_foundry_instances` + `ai_foundry_models`.
    One backend is created per Foundry instance, priority 1 for instance 0,
    priority 2 for subsequent instances; models are grouped by
    `ai_service_index`.

    Populate this variable ONLY when you need non-Foundry backends
    exclusively (e.g. external Azure OpenAI, third-party LLM gateway). When
    non-empty, it REPLACES the auto-derived list entirely.

    To keep auto-derivation AND add external backends, leave this empty and
    use `extra_llm_backends` instead.

    Each `supported_models` entry is an object (mirrors Bicep).
  EOT
  type = list(object({
    backend_id   = string
    backend_type = string # ai-foundry, azure-openai, external
    endpoint     = string
    auth_scheme  = string           # managedIdentity, apiKey, token
    auth_type    = optional(string) # 'managed-identity'|'aws-sigv4'|'api-key-bearer'|'api-key-header'|'none'
    auth_config = optional(object({
      named_value_key = optional(string)
    }))
    supported_models = list(object({
      name                = string
      sku                 = optional(string, "Standard")
      capacity            = optional(number, 100)
      modelFormat         = optional(string, "OpenAI")
      modelVersion        = optional(string, "1")
      apiVersion          = optional(string, "2024-02-15-preview")
      timeout             = optional(number, 120)
      inferenceApiVersion = optional(string, "")
      retirementDate      = optional(string, "")
    }))
    priority = optional(number, 1)
    weight   = optional(number, 100)
  }))
  default = []
}
variable "extra_llm_backends" {
  description = <<-EOT
    OPTIONAL — APPENDED to the auto-derived Foundry backends.

    Use to mix Foundry (auto-derived) with external backends (Azure OpenAI
    outside Foundry, third-party endpoints, etc.) in the same gateway without
    losing auto-derivation. Same object shape as `llm_backend_config`.

    Ignored when `llm_backend_config` is set (full override takes precedence).
  EOT
  type = list(object({
    backend_id   = string
    backend_type = string
    endpoint     = string
    auth_scheme  = string           # managedIdentity, apiKey, token
    auth_type    = optional(string) # 'managed-identity'|'aws-sigv4'|'api-key-bearer'|'api-key-header'|'none'
    auth_config = optional(object({
      named_value_key = optional(string)
    }))
    supported_models = list(object({
      name                = string
      sku                 = optional(string, "Standard")
      capacity            = optional(number, 100)
      modelFormat         = optional(string, "OpenAI")
      modelVersion        = optional(string, "1")
      apiVersion          = optional(string, "2024-02-15-preview")
      timeout             = optional(number, 120)
      inferenceApiVersion = optional(string, "")
      retirementDate      = optional(string, "")
    }))
    priority = optional(number, 1)
    weight   = optional(number, 100)
  }))
  default = []
}
variable "enable_foundry_apim_connection" {
  description = "Create a dedicated APIM subscription for Foundry → APIM connections + optional per-project connections."
  type        = bool
  default     = false
}
variable "enable_api_center" {
  description = "Deploy API Center as AI Registry"
  type        = bool
  default     = true
}
variable "enable_api_center_onboarding" {
  description = "Register each gateway API in the API Center (requires enable_api_center=true)."
  type        = bool
  default     = false
}
variable "api_center_sku" {
  description = "SKU for API Center service. Free tier is 'Free', paid tier is 'Standard'."
  type        = string
  default     = "Free"

  validation {
    condition     = contains(["Free", "Standard"], var.api_center_sku)
    error_message = "SKU must be 'Free' or 'Standard'."
  }
}
variable "enable_azure_ai_search" {
  description = "Enable Azure AI Search Index API in APIM."
  type        = bool
  default     = false
}
variable "ai_search_instances" {
  description = "Optional list of existing AI Search endpoints to register as APIM backends."
  type = list(object({
    name     = string
    endpoint = string
  }))
  default = []
}
variable "enable_openai_realtime" {
  description = "Enable OpenAI Realtime WebSocket API in APIM."
  type        = bool
  default     = false
}
variable "enable_document_intelligence" {
  description = "Enable Document Intelligence APIs (legacy + v4) in APIM."
  type        = bool
  default     = false
}
variable "enable_ai_model_inference" {
  description = "Enable Azure AI Model Inference API in APIM."
  type        = bool
  default     = false
}
variable "enable_unified_ai_api" {
  description = "Enable wildcard Unified AI API in APIM."
  type        = bool
  default     = false
}
variable "enable_pii_redaction" {
  description = "Enable PII detection and masking via Language Service"
  type        = bool
  default     = true

  validation {
    condition     = !var.enable_pii_redaction || length(var.ai_foundry_instances) > 0 || trimspace(var.external_foundry_endpoint) != ""
    error_message = "enable_pii_redaction is true but no Foundry endpoint is available: either set ai_foundry_instances to deploy Foundry locally, or set external_foundry_endpoint to the endpoint of the Foundry instance deployed by the sibling terraform-ai-foundry landing zone. Otherwise PII redaction silently becomes a no-op."
  }
}
variable "enable_pii_anonymization" {
  description = "Create policy fragments for PII anonymization/deanonymization."
  type        = bool
  default     = true
}
variable "enable_content_safety" {
  description = "Enable Azure AI Content Safety"
  type        = bool
  default     = true

  validation {
    condition     = !var.enable_content_safety || length(var.ai_foundry_instances) > 0 || trimspace(var.external_foundry_endpoint) != ""
    error_message = "enable_content_safety is true but no Foundry endpoint is available: either set ai_foundry_instances to deploy Foundry locally, or set external_foundry_endpoint to the endpoint of the Foundry instance deployed by the sibling terraform-ai-foundry landing zone. Otherwise Content Safety silently becomes a no-op."
  }
}
variable "external_foundry_endpoint" {
  description = <<-EOT
    Primary AI Foundry endpoint URL to use for PII redaction / Content Safety
    named values when `ai_foundry_instances` is empty (split-repo deployments
    where Foundry is provisioned by a separate landing zone, e.g.
    terraform-ai-foundry). Ignored when `ai_foundry_instances` is non-empty,
    in which case the locally deployed Foundry instance's endpoint is used
    instead. Required when `enable_pii_redaction` or `enable_content_safety`
    is true and `ai_foundry_instances` is empty.
  EOT
  type        = string
  default     = ""
}
variable "enable_ai_gateway_pii_redaction" {
  description = "Enable PII redaction inside the AI gateway (distinct from PII service deployment)."
  type        = bool
  default     = false
}
variable "configure_circuit_breaker" {
  description = "Enable per-backend circuit breaker rules."
  type        = bool
  default     = true
}
variable "enable_embeddings_backend" {
  description = "Register a Foundry embeddings backend for semantic caching."
  type        = bool
  default     = false
}
variable "embeddings_backend_url" {
  description = "Foundry embeddings deployment endpoint (consumed only when enable_embeddings_backend = true)."
  type        = string
  default     = ""
}
variable "primary_foundry_embedding_model_name" {
  description = "Embeddings model used for semantic-cache embeddings backend."
  type        = string
  default     = ""
}
variable "enable_entra_id_setup" {
  description = "Port of entra-id-setup/setup.ps1. When true, creates an app registration + service principal + client secret and writes the secret to Key Vault; the app's client_id/tenant overrides jwt_* variables and populates APIM JWT-* named values."
  type        = bool
  default     = false
}
variable "enable_jwt_auth" {
  description = "Populate JWT-* named values (TenantId/AppRegistrationId/Issuer/OpenIdConfigUrl)."
  type        = bool
  default     = false
}
variable "entra_auth_enabled" {
  description = "Enable Entra ID JWT validation on APIM"
  type        = bool
  default     = false
}
variable "entra_tenant_id" {
  description = "Entra ID tenant ID for JWT validation"
  type        = string
  default     = ""
}
variable "entra_client_id" {
  description = "Entra ID client ID (application ID)"
  type        = string
  default     = ""
}
variable "entra_audience" {
  description = "Entra ID audience (resource identifier)"
  type        = string
  default     = ""
}
variable "is_mcp_sample_deployed" {
  description = "Deploy the sample MCP server (weather-api / weather-mcp / ms-learn-mcp)."
  type        = bool
  default     = false
}
variable "enable_logic_app_private_endpoint" {
  description = "Create a Logic App inbound private endpoint using the enterprise azurewebsites private DNS zone."
  type        = bool
  default     = false
}
variable "logic_app_site_public_network_access_enabled" {
  description = "Keep public Logic App access during staging; disable only after private site/SCM access is verified."
  type        = bool
  default     = true
}
variable "logic_app_private_access_verified" {
  description = "Confirm client and deployment-runner connectivity to the private site and SCM endpoints."
  type        = bool
  default     = false
}
variable "logic_app_runtime_connectivity_verified" {
  description = "Attest that the Logic App can resolve and access its runtime storage (including Azure Files), and the deployment runner can reach all storage/publishing endpoints it uses. Set true only after recording successful checks for the current QA network configuration."
  type        = bool
  default     = false
}
variable "logic_app_storage_public_network_access_enabled" {
  description = "Allow public runtime-storage access during bootstrap. Disable after runtime and deployment-runner private storage connectivity is verified."
  type        = bool
  default     = true
  validation {
    condition     = var.logic_app_storage_public_network_access_enabled || var.logic_app_runtime_connectivity_verified
    error_message = "Private-only Logic App storage requires verified runtime and deployment-runner storage connectivity; record the checks before setting logic_app_runtime_connectivity_verified=true."
  }
}
variable "enable_logic_app_storage_diagnostics" {
  description = "Send supported runtime Blob/File/Queue/Table service diagnostics to the existing workspace."
  type        = bool
  default     = false
}
variable "enable_key_vault_diagnostics" {
  description = "Send the Key Vault's supported audit, policy-evaluation and metric categories to the existing workspace."
  type        = bool
  default     = false
}
variable "enable_redis_diagnostics" {
  description = "Send Azure Managed Redis cluster metrics and database connection-event logs to the existing workspace."
  type        = bool
  default     = false
}
variable "enable_logic_app_code_deploy" {
  description = "Publish Logic App workflow code (src/usage-ingestion-logicapp) during `terraform apply`. Requires az CLI with the `functionapp` extension."
  type        = bool
  default     = false
  validation {
    condition     = !can(regex("(^|-)qa($|-)", var.environment_name)) || !var.enable_logic_app_code_deploy || var.logic_app_runtime_connectivity_verified
    error_message = "QA workflow publication requires verified runtime DNS/storage and deployment-runner connectivity. Record successful checks before setting logic_app_runtime_connectivity_verified=true."
  }
}
variable "logic_app_sku_tier" {
  description = "Logic App (Standard) SKU tier"
  type        = string
  default     = "WorkflowStandard"
}
variable "logic_app_sku_size" {
  description = "Logic App (Standard) SKU size"
  type        = string
  default     = "WS1"
}
variable "use_azure_monitor_private_link_scope" {
  description = "Create an Azure Monitor Private Link Scope (AMPLS) for private ingestion."
  type        = bool
  default     = false
}
variable "azure_monitor_log_settings" {
  description = "Per-API Azure Monitor body-logging limits."
  type = object({
    enabled                 = optional(bool, true)
    log_request_body_bytes  = optional(number, 8192)
    log_response_body_bytes = optional(number, 8192)
  })
  default = {}
}
variable "app_insights_log_settings" {
  description = "Per-API Application Insights body-logging limits."
  type = object({
    enabled                 = optional(bool, true)
    log_request_body_bytes  = optional(number, 8192)
    log_response_body_bytes = optional(number, 8192)
    sampling_percentage     = optional(number, 100)
  })
  default = {}
}
variable "enable_apim_gateway" {
  description = "Deploy the API Management gateway. Set false to skip APIM entirely (e.g. when the target region/subscription rejects new APIM service creation) while still deploying every other landing-zone component. When false, apim_gateway_url/apim_name/universal_llm_api_url/azure_openai_api_url outputs are empty and APIM-dependent integrations (Foundry connections, Logic App gateway-key secret) are skipped."
  type        = bool
  default     = true
}
variable "cosmos_db_offer_type" {
  description = "Contract-check value only (not passed to the module). Must equal \"Standard\", the value hardcoded by the pinned upstream module's Cosmos DB account; used only to detect drift from that assumption."
  type        = string
}
variable "cosmos_db_kind" {
  description = "Contract-check value only (not passed to the module). Must equal \"GlobalDocumentDB\", the value hardcoded by the pinned upstream module's Cosmos DB account; used only to detect drift from that assumption."
  type        = string
}
variable "cosmos_db_enable_serverless" {
  description = "Use serverless Cosmos DB; false provisions cosmos_db_rus as shared database throughput. Review migration/replacement before changing an existing account's mode."
  type        = bool
}
variable "cosmos_db_consistency_level" {
  description = "Contract-check value only (not passed to the module). Must equal \"Session\", the consistency level hardcoded by the pinned upstream module's Cosmos DB account; used only to detect drift from that assumption."
  type        = string
}
variable "cosmos_db_backup_type" {
  description = "Contract-check value only (not passed to the module). Must equal \"Periodic\", the backup type hardcoded by the pinned upstream module's Cosmos DB account; used only to detect drift from that assumption."
  type        = string
}
variable "cosmos_db_backup_storage_redundancy" {
  description = "Cosmos DB periodic backup storage redundancy: Local, Geo, or Zone."
  type        = string

  validation {
    condition     = contains(["Local", "Geo", "Zone"], var.cosmos_db_backup_storage_redundancy)
    error_message = "Cosmos DB periodic backup redundancy must be Local, Geo, or Zone."
  }
}
variable "eventhub_sku" {
  description = "Contract-check value only (not passed to the module). Must equal \"Standard\", the SKU hardcoded by the pinned upstream module's Event Hubs namespace; used only to detect drift from that assumption."
  type        = string
}
variable "eventhub_auto_inflate_enabled" {
  description = "Contract-check value only (not passed to the module). Must be true because the pinned upstream module hardcodes Event Hubs auto-inflate on; used only to detect drift from that assumption."
  type        = bool
}
variable "eventhub_maximum_throughput_units" {
  description = "Contract-check value only (not passed to the module). Must equal 20, the auto-inflate ceiling hardcoded by the pinned upstream module's Event Hubs namespace; used only to detect drift from that assumption."
  type        = number
}
variable "eventhub_message_retention_days" {
  description = "Contract-check value only (not passed to the module). Must equal 7, the retention period hardcoded by the pinned upstream module's Event Hubs namespace; used only to detect drift from that assumption."
  type        = number
}
variable "log_analytics_sku" {
  description = "Contract-check value only (not passed to the module). Must equal \"PerGB2018\", the SKU hardcoded by the pinned upstream module's Log Analytics workspace; used only to detect drift from that assumption."
  type        = string
}
variable "log_analytics_retention_days" {
  description = "Log Analytics workspace retention in days (30-730)."
  type        = number

  validation {
    condition     = var.log_analytics_retention_days >= 30 && var.log_analytics_retention_days <= 730 && floor(var.log_analytics_retention_days) == var.log_analytics_retention_days
    error_message = "Log Analytics retention must be a whole number between 30 and 730 days."
  }
}
variable "azure_monitor_private_link_scope_name" {
  description = "Name of the Azure Monitor Private Link Scope."
  type        = string
  default     = null
}
variable "external_foundry_subscription_id" {
  description = "Subscription containing Foundry resources deployed by the separate Foundry landing zone."
  type        = string
  default     = ""
}

variable "external_foundry_resource_ids" {
  description = "Foundry account resource IDs receiving Cognitive Services User for the Gateway APIM identity."
  type        = set(string)
  default     = []

  validation {
    condition = alltrue([
      for resource_id in var.external_foundry_resource_ids : can(regex(
        "^/subscriptions/[0-9a-fA-F-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.CognitiveServices/accounts/[^/]+$",
        resource_id
      ))
    ])
    error_message = "Each external Foundry resource ID must be a Cognitive Services account ARM ID."
  }
}
variable "custom_nsg_security_rules" {
  description = "Extra inbound/outbound rules added to the APIM, private endpoint, Logic App, and agent subnet NSGs. Empty adds no rules."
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
