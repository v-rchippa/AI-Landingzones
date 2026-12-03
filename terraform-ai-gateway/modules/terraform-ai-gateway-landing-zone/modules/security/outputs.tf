output "key_vault_id" {
  value = azurerm_key_vault.citadel.id
  # Delay consumers that write secrets, not Entra's independent Graph lookups.
  depends_on = [
    time_sleep.wait_for_kv_rbac,
    time_sleep.wait_for_kv_acl,
    null_resource.readd_runner_ip,
  ]
}
output "key_vault_uri" { value = azurerm_key_vault.citadel.vault_uri }
output "key_vault_name" { value = azurerm_key_vault.citadel.name }
