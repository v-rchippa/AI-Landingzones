variable "resource_group_name" { type = string }
variable "location" { type = string }
variable "tags" { type = map(string) }
variable "account_name" { type = string }
variable "throughput_rus" { type = number }
variable "enable_serverless" {
  description = "Use serverless instead of provisioned shared database throughput."
  type        = bool
  default     = true
}
variable "backup_storage_redundancy" {
  description = "Periodic backup storage redundancy."
  type        = string
  default     = "Local"
  validation {
    condition     = contains(["Local", "Geo", "Zone"], var.backup_storage_redundancy)
    error_message = "Periodic backup redundancy must be Local, Geo, or Zone."
  }
}
variable "public_network_access" { type = string }
variable "subnet_id" { type = string }
variable "vnet_id" { type = string }
variable "dns_zone_id" { type = string }
variable "managed_identity_principal_id" { type = string }
variable "log_analytics_id" {
  type    = string
  default = ""
}

# -----------------------------------------------------------------------------
# HARDENING (Checkov)
# -----------------------------------------------------------------------------

variable "local_authentication_enabled" {
  description = <<-EOT
    Whether Cosmos DB primary/secondary master keys can be used for auth (CKV_AZURE_140).
    Defaults to true because module.logic_app currently consumes
    azurerm_cosmosdb_account.citadel.primary_sql_connection_string (a key-based
    connection string) for its Cosmos DB app setting. Disabling local auth
    requires first migrating the Logic App workflow to Cosmos DB's
    AAD/RBAC-based SDK auth (it already has "Cosmos DB Built-in Data
    Contributor" via azurerm_cosmosdb_sql_role_assignment.uami_data_contributor)
    and removing the connection-string app setting — a functional change,
    not just a flag flip.
  EOT
  type        = bool
  default     = true
}

variable "enable_customer_managed_key" {
  description = <<-EOT
    Encrypt Cosmos DB data at rest with a customer-managed key instead of
    Microsoft-managed keys (CKV_AZURE_100). Default false.

    Two-step rollout required on first enable (Cosmos DB CMK bootstrap
    limitation, not a Terraform limitation): (1) apply once with this flag
    true but var.customer_managed_key_id left blank — this only adds the
    account's system-assigned identity and the Key Vault role assignment;
    (2) once the role assignment has propagated, apply again with
    var.customer_managed_key_id set to attach the key.
  EOT
  type        = bool
  default     = false
}

variable "customer_managed_key_vault_id" {
  description = "Key Vault resource ID that will grant the Cosmos DB account's identity access to the CMK. Required when enable_customer_managed_key = true."
  type        = string
  default     = ""
}

variable "customer_managed_key_id" {
  description = "Full Key Vault key ID (https://<vault>.vault.azure.net/keys/<name>/<version>) to use for Cosmos DB CMK encryption. Leave blank on the first apply after setting enable_customer_managed_key = true (see its description); set once the Key Vault role assignment has propagated."
  type        = string
  default     = ""
}
