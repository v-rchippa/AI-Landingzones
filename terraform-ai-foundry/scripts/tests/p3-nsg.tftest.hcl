run "dev_baseline" {
  command = plan

  assert {
    condition     = var.dns_servers == toset(["10.60.240.161", "10.70.240.161"])
    error_message = "Dev must use both customer enterprise DNS resolvers instead of Azure-provided DNS."
  }

  assert {
    condition     = var.p3_nsg_rules_approved && var.p3_use_recommended_nsg_rules && length(local.p3_effective_nsg_rules) == 2
    error_message = "Dev must enable the authorized baseline for both P3 subnets."
  }
  assert {
    condition = alltrue([
      for role, rules in local.p3_effective_nsg_rules :
      rules.same_subnet_inbound.source_address_prefix == local.p3_hosting_subnets[role].address_prefix &&
      rules.same_subnet_inbound.destination_address_prefix == local.p3_hosting_subnets[role].address_prefix &&
      rules.same_subnet_outbound.destination_address_prefix == local.p3_hosting_subnets[role].address_prefix &&
      rules.load_balancer_in.source_address_prefix == "AzureLoadBalancer" &&
      rules.load_balancer_in.destination_port_range == "30000-32767" &&
      rules.private_endpoints_out.destination_address_prefix == var.private_endpoint_subnet_address_prefix &&
      rules.private_endpoints_out.destination_port_ranges == toset(["443", "5671"]) &&
      rules.platform_registry_out.destination_address_prefix == "MicrosoftContainerRegistry" &&
      rules.platform_frontdoor_out.destination_address_prefix == "AzureFrontDoor.FirstParty" &&
      rules.platform_identity_out.destination_address_prefix == "AzureActiveDirectory" &&
      rules.platform_monitoring_out.destination_address_prefix == "AzureMonitor" &&
      rules.platform_storage_out.destination_address_prefix == "Storage.westus3" &&
      rules.deny_other_inbound.access == "Deny" &&
      rules.deny_other_outbound.access == "Deny" &&
      length(rules) == 12 &&
      alltrue([
        for rule in values(rules) :
        try(rule.destination_address_prefix != "AzurePlatformDNS", true)
      ]) &&
      length(distinct([for rule in values(rules) : rule.priority])) == length(rules)
    ])
    error_message = "P3 must preserve platform/private endpoint access, isolate each environment and explicitly deny other traffic."
  }
}

run "reject_platform_dns_allow" {
  command = plan
  variables {
    p3_nsg_security_rules = {
      invalid_dns_allow = {
        name                       = "Invalid-Platform-DNS-Allow"
        priority                   = 210
        direction                  = "Outbound"
        access                     = "Allow"
        protocol                   = "*"
        source_port_range          = "*"
        destination_port_range     = "53"
        source_address_prefix      = "10.63.96.0/23"
        destination_address_prefix = "AzurePlatformDNS"
      }
    }
  }
  expect_failures = [var.p3_nsg_security_rules]
}

run "custom_only_rules_preserved" {
  command = plan
  variables {
    p3_use_recommended_nsg_rules = false
    p3_nsg_security_rules = {
      private_https = {
        name                       = "Allow-Private-HTTPS"
        priority                   = 250
        direction                  = "Outbound"
        access                     = "Allow"
        protocol                   = "Tcp"
        source_port_range          = "*"
        destination_port_range     = "443"
        source_address_prefix      = "10.63.96.0/23"
        destination_address_prefix = "10.63.80.0/20"
      }
    }
  }
  assert {
    condition = alltrue([
      for rules in values(local.p3_effective_nsg_rules) :
      length(rules) == 1 && rules.private_https.destination_port_range == "443"
    ])
    error_message = "The existing custom-only policy path must remain supported."
  }
}

run "reject_ambiguous_address_selectors" {
  command = plan
  variables {
    p3_nsg_security_rules = {
      invalid_dns = {
        name                         = "Invalid-DNS"
        priority                     = 250
        direction                    = "Outbound"
        access                       = "Allow"
        protocol                     = "*"
        source_port_range            = "*"
        destination_port_range       = "53"
        source_address_prefix        = "10.63.96.0/23"
        destination_address_prefix   = "AzurePlatformDNS"
        destination_address_prefixes = ["10.60.240.161", "10.70.240.161"]
      }
    }
  }
  expect_failures = [var.p3_nsg_security_rules]
}

run "custom_dns" {
  command = plan
  variables {
    dns_servers = ["10.60.240.161", "10.70.240.161"]
  }
  assert {
    condition = alltrue([
      for rules in values(local.p3_effective_nsg_rules) :
      rules.custom_dns_out.destination_address_prefixes == toset(["10.60.240.161", "10.70.240.161"]) &&
      rules.custom_dns_out.destination_port_range == "53"
    ])
    error_message = "Configured enterprise resolvers must be allowed on DNS only."
  }
}

run "disabled_baseline_preserves_opt_in" {
  command = plan
  variables {
    p3_use_recommended_nsg_rules = false
  }
  assert {
    condition     = alltrue([for rules in values(local.p3_effective_nsg_rules) : length(rules) == 0])
    error_message = "Disabling the recommended baseline must not silently add rules."
  }
}

run "disabled_onboarding" {
  command = plan
  variables {
    p3_hosting_subnets = null
  }
  assert {
    condition     = length(local.p3_effective_nsg_rules) == 0
    error_message = "Disabled onboarding must not generate P3 NSGs."
  }
}
