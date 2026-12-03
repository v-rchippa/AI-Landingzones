output "api_center_id" {
  # Uses the deterministic local (constructed from the statically-known
  # name/parent_id, not server-generated) rather than indexing into the
  # resource instance — see the locals block in main.tf for the full
  # explanation. Correct even before api_center has been created in state.
  value = var.enable_api_center ? local.api_center_id : ""
}

output "api_center_name" {
  value = var.enable_api_center ? local.apic_service_name : ""
}

