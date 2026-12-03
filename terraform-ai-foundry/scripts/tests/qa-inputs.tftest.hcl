run "qa_subscription_network_and_optional_resources" {
  command = plan
  assert {
    condition = (
      var.environment == "qa" &&
      var.subscription_id == "0e5a15d9-c1bb-4c19-97fb-7305e337f188" &&
      var.location == "westus3" &&
      var.resource_group_name == "WU3-AI-FOUNDRY-QA-RG" &&
      var.vnet_name == "wu3-vnet-ai-foundry-qa" &&
      var.vnet_address_space == "10.64.64.0/18" &&
      var.agent_subnet_address_prefix == "10.64.64.0/20" &&
      var.private_endpoint_subnet_address_prefix == "10.64.80.0/20" &&
      var.jump_vm == null && var.p3_hosting_subnets == null &&
      var.workload_subnet.name == "wu3-ai-foundry-workload-qa-net" &&
      var.workload_subnet.address_prefix == "10.64.98.32/27"
    )
    error_message = "QA must target the approved subscription/ranges, include the Dev-style workload subnet, and create no jump VM or P3 subnets."
  }
  assert {
    condition = (
      var.dns_servers == toset(["10.60.240.161", "10.70.240.161"]) &&
      var.nsg_security_rules["dns_out"].source_address_prefix == "10.64.0.0/17" &&
      var.nsg_security_rules["dns_out"].destination_address_prefixes == toset(["10.60.240.161/32", "10.70.240.161/32", "10.60.4.68/32"]) &&
      var.nsg_security_rules["rule01"].destination_address_prefixes == toset(["10.64.0.0/18", "10.64.64.0/18"])
    )
    error_message = "QA DNS and intra-spoke rules must use QA allocations, not Dev."
  }
}

run "qa_approved_jump_hosts_and_platform_https" {
  command = plan
  assert {
    condition = (
      var.nsg_security_rules["jumphosts_in"].priority == 200 &&
      var.nsg_security_rules["jumphosts_in"].direction == "Inbound" &&
      var.nsg_security_rules["jumphosts_in"].access == "Allow" &&
      var.nsg_security_rules["jumphosts_in"].protocol == "*" &&
      var.nsg_security_rules["jumphosts_in"].source_port_range == "*" &&
      var.nsg_security_rules["jumphosts_in"].destination_port_range == "*" &&
      toset(var.nsg_security_rules["jumphosts_in"].source_address_prefixes) == toset(["10.60.2.8/32", "10.60.2.9/32"]) &&
      var.nsg_security_rules["jumphosts_in"].destination_address_prefix == "10.64.0.0/17" &&
      var.nsg_security_rules["deny_private_in"].priority == 4000 &&
      var.nsg_security_rules["deny_private_in"].access == "Deny"
    )
    error_message = "QA must allow only the two approved jump-host sources on the temporary testing rule before retaining the private-source deny."
  }
  assert {
    condition = alltrue([
      for index, tag in [
        "AzureActiveDirectory", "AzureResourceManager", "AzureMonitor", "AzureKeyVault",
        "MicrosoftContainerRegistry", "AzureFrontDoor.FirstParty", "AzureConnectors"
        ] : length([
          for rule in values(var.nsg_security_rules) : rule
          if rule.direction == "Outbound" && rule.access == "Allow" &&
          rule.protocol == "Tcp" && rule.destination_port_range == "443" &&
          rule.source_address_prefix == "10.64.0.0/17" &&
          rule.destination_address_prefix == tag && rule.priority == 220 + index
      ]) == 1
    ])
    error_message = "QA must include exactly one explicit HTTPS rule per approved Azure service tag, using QA source ranges and priorities 220-226."
  }
}

run "qa_sql_rule_updates_existing_identity" {
  command = plan
  assert {
    condition = (
      !contains(keys(var.nsg_security_rules), "devvms_sql_in") &&
      var.nsg_security_rules["devvms_sql_storage_in"].name == "Allow-DevVMs-SQL-Storage-In" &&
      var.nsg_security_rules["devvms_sql_storage_in"].priority == 220 &&
      var.nsg_security_rules["devvms_sql_storage_in"].direction == "Inbound" &&
      var.nsg_security_rules["devvms_sql_storage_in"].access == "Allow" &&
      var.nsg_security_rules["devvms_sql_storage_in"].protocol == "Tcp" &&
      var.nsg_security_rules["devvms_sql_storage_in"].destination_port_range == "1433" &&
      var.nsg_security_rules["devvms_sql_storage_in"].destination_port_ranges == null &&
      toset(var.nsg_security_rules["devvms_sql_storage_in"].source_address_prefixes) == toset(["10.60.50.32/27", "10.60.40.0/26"]) &&
      toset(var.nsg_security_rules["devvms_sql_storage_in"].destination_address_prefixes) == toset(["10.64.80.0/20"])
    )
    error_message = "QA SQL access must retain the deployed Terraform key and Azure name for an in-place update, while allowing only TCP/1433 from the approved source subnets."
  }
  assert {
    condition = (
      var.nsg_security_rules["internal_pe_https_in"].priority == 221 &&
      var.nsg_security_rules["internal_pe_https_in"].direction == "Inbound" &&
      var.nsg_security_rules["internal_pe_https_in"].access == "Allow" &&
      var.nsg_security_rules["internal_pe_https_in"].protocol == "Tcp" &&
      var.nsg_security_rules["internal_pe_https_in"].destination_port_range == "443" &&
      toset(var.nsg_security_rules["internal_pe_https_in"].source_address_prefixes) == toset(["10.0.0.0/8", "172.16.0.0/12"]) &&
      toset(var.nsg_security_rules["internal_pe_https_in"].destination_address_prefixes) == toset(["10.64.80.0/20"])
    )
    error_message = "QA must retain the separately approved internal private-endpoint HTTPS rule."
  }
}

run "qa_production_service_baseline_and_dev_tags" {
  command = plan
  assert {
    condition = (
      var.foundry_name == "wu3-ai-foundry-qa" && var.ai_foundry_sku == "S0" &&
      var.ai_search_sku == "standard" && var.ai_search_replica_count == 3 && var.ai_search_partition_count == 1 &&
      var.cosmos_db_backup_type == "Continuous" && var.cosmos_db_backup_tier == "Continuous7Days" &&
      var.storage_account_replication_type == "ZRS" && var.key_vault_sku == "standard" &&
      length(var.model_deployments) == 0
    )
    error_message = "QA needs production-like service settings without unapproved model deployments."
  }
  assert {
    condition = (
      var.tags.CostCode == "001.80173.801056.883210" &&
      var.tags.Owner == "Candy Lau Pindrik" && var.tags.Department == "Data Office" &&
      var.tags.Team == "Unassigned-PendingCustomerConfirmation" &&
      var.tags.Criticality == "Medium" && var.tags.DataClass == "Confidential"
    )
    error_message = "QA must retain the Dev shared/backend governance values."
  }
}
