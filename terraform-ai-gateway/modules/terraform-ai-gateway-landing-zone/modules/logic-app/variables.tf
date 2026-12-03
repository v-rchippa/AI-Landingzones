variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "tags" { type = map(string) }
variable "environment_name" { type = string }
variable "random_suffix" { type = string }
variable "name" {
  description = "Logic App (Standard) resource name. Leave empty for auto-generated (logic-usage-<environment_name>-<random_suffix>)."
  type        = string
  default     = ""
}
variable "storage_account_name" {
  description = "Logic App runtime storage account name (lowercase letters/numbers only, 3-24 chars, globally unique). Leave empty for auto-generated (stla<random_suffix>)."
  type        = string
  default     = ""
}
variable "sku_tier" { type = string }
variable "sku_size" { type = string }
variable "subnet_id" { type = string }
variable "eventhub_endpoint_host" {
  type        = string
  description = "EventHub namespace FQDN (e.g. evhns-xxx.servicebus.windows.net)"
}
variable "cosmos_db_endpoint" { type = string }
variable "app_insights_connection_string" {
  type      = string
  sensitive = true
}
variable "managed_identity_id" { type = string }
variable "managed_identity_client_id" { type = string }
variable "managed_identity_principal_id" { type = string }
variable "log_analytics_id" {
  type    = string
  default = ""
}

variable "enable_storage_diagnostics" {
  type    = bool
  default = false
}
variable "enable_private_endpoint" {
  type    = bool
  default = false
}
variable "site_public_network_access_enabled" {
  type    = bool
  default = true
}
variable "private_access_verified" {
  type    = bool
  default = false
}
variable "dns_zone_id_site" {
  type    = string
  default = ""
}

# -----------------------------------------------------------------------------
# Extended Logic App configuration
# -----------------------------------------------------------------------------

variable "eventhub_namespace_name" {
  type        = string
  description = "EventHub namespace name (not FQDN)."
  default     = ""
}

variable "eventhub_ai_usage_hub_name" {
  type    = string
  default = ""
}

variable "eventhub_pii_usage_hub_name" {
  type    = string
  default = ""
}

variable "cosmos_db_connection_string" {
  description = "Cosmos DB connection string for AppSettings AzureCosmosDB_connectionString. Must be provided if enable_cosmos_role_assignment=true since the Logic App needs it to connect and verify the role assignment at startup."
  type        = string
  default     = ""
}

variable "cosmos_db_account_name" {
  type        = string
  description = "Cosmos DB account name (for AppSettings CosmosDBAccount)."
  default     = ""
}

variable "cosmos_db_database_name" {
  type    = string
  default = ""
}

variable "cosmos_db_container_config" {
  type    = string
  default = ""
}

variable "cosmos_db_container_usage" {
  type    = string
  default = ""
}

variable "cosmos_db_container_pii" {
  type    = string
  default = ""
}

variable "cosmos_db_container_llm_usage" {
  type    = string
  default = ""
}

variable "cosmos_db_account_id" {
  description = "Cosmos DB account ID for SQL role assignment on Logic App system-assigned principal."
  type        = string
  default     = ""
}

variable "apim_app_insights_name" {
  description = "Name of the APIM-side Application Insights (AppSettings AppInsights_Name)."
  type        = string
  default     = ""
}

variable "apim_app_insights_rg" {
  description = "Resource group of the APIM-side Application Insights."
  type        = string
  default     = ""
}

variable "subscription_id" {
  type    = string
  default = ""
}

variable "content_share_name" {
  description = "Logic App content share (WEBSITE_CONTENTSHARE). Leave blank to auto-derive."
  type        = string
  default     = ""
}

variable "pe_subnet_id" {
  description = "Private-endpoint subnet ID for the storage account (blob/file/table/queue PEs)."
  type        = string
  default     = ""
}

variable "enable_storage_private_endpoints" {
  description = "Whether to create private endpoints for the Logic App storage account (blob/file/table/queue). Must be known at plan time."
  type        = bool
  default     = true
}

variable "enable_cosmos_role_assignment" {
  description = "Whether to create the Cosmos SQL role assignment for the Logic App system MI. Must be known at plan time."
  type        = bool
  default     = true
}

variable "dns_zone_id_blob" {
  type    = string
  default = ""
}

variable "dns_zone_id_file" {
  type    = string
  default = ""
}

variable "dns_zone_id_table" {
  type    = string
  default = ""
}

variable "dns_zone_id_queue" {
  type    = string
  default = ""
}

variable "create_azuremonitor_api_connection" {
  description = "Create the Logic App 'azuremonitorlogs' API connection and grant access to the system-assigned MI."
  type        = bool
  default     = true
}

# -----------------------------------------------------------------------------
# Workflow-code publish (see LOGIC_APP_CODE_PORT.md)
# Mirrors `azd deploy usageProcessingLogicApp` — zips the Logic App Standard
# project folder and pushes via `az logicapp deployment source config-zip`.
# -----------------------------------------------------------------------------

variable "enable_code_deploy" {
  description = "If true, zip and publish the Logic App Standard project folder (src/usage-ingestion-logicapp) as part of apply."
  type        = bool
  default     = true
}

variable "code_source_path" {
  description = "Absolute path to the Logic App Standard project folder. Leave blank to skip when enable_code_deploy=false."
  type        = string
  default     = "src/usage-ingestion-logicapp"
}

# -----------------------------------------------------------------------------
# HARDENING (Checkov) — storage account
# -----------------------------------------------------------------------------

variable "replication_type" {
  description = "Storage account replication type (CKV_AZURE_206). Defaults to \"LRS\" to avoid an unannounced cost increase; set to \"ZRS\" or \"GRS\" for zone/region redundancy."
  type        = string
  default     = "LRS"
}

variable "public_network_access_enabled" {
  description = "Whether the Logic App storage account allows public network access (CKV_AZURE_59). Defaults to true; set false once all consumers (deployer IP, CI) can reach the account only via the VNet/private endpoints."
  type        = bool
  default     = true
}

variable "shared_access_key_enabled" {
  description = "Whether the storage account allows Shared Key (account key) authorization (CKV2_AZURE_40). Defaults to true — required because azurerm_logic_app_standard.storage_account_access_key uses a key-based AzureWebJobsStorage connection string. Disabling this requires migrating the Logic App runtime storage connection to identity-based auth first."
  type        = bool
  default     = true
}

variable "enable_customer_managed_key" {
  description = "Encrypt the storage account with a customer-managed key instead of Microsoft-managed keys (CKV2_AZURE_1). Default false. When true, var.customer_managed_key_vault_id and var.customer_managed_key_name must be set."
  type        = bool
  default     = false
}

variable "customer_managed_key_vault_id" {
  description = "Key Vault resource ID holding the customer-managed key. Required when enable_customer_managed_key = true."
  type        = string
  default     = ""
}

variable "customer_managed_key_name" {
  description = "Name of the Key Vault key to use for customer-managed-key encryption. Required when enable_customer_managed_key = true."
  type        = string
  default     = ""
}

variable "customer_managed_key_version" {
  description = "Optional specific version of the customer-managed key. Leave blank to always use the latest version."
  type        = string
  default     = ""
}

# -----------------------------------------------------------------------------
# HARDENING (Checkov) — App Service Plan
# -----------------------------------------------------------------------------

variable "zone_balancing_enabled" {
  description = "Spread Service Plan instances across availability zones (CKV_AZURE_225). Default false — requires a zone-redundant-capable region/SKU and worker_count >= 2 (extra cost)."
  type        = bool
  default     = false
}

variable "worker_count" {
  description = "Fixed minimum instance count for the Service Plan (CKV_AZURE_212). Default 0 leaves scaling on the plan's default/elastic behavior. Set to >= 2 for guaranteed failover capacity (extra cost); required (>= 2) when zone_balancing_enabled = true."
  type        = number
  default     = 0
}
