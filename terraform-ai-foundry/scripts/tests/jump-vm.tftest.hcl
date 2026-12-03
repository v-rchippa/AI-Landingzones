run "dev_uses_customer_jumpbox" {
  command = plan

  assert {
    condition = (
      var.environment == "dev" &&
      var.jump_vm == null
    )
    error_message = "Dev must use the customer-provided jumpbox, with the additional Terraform validation VM disabled."
  }
}

run "jump_vm_disabled" {
  command = plan
  variables {
    jump_vm = null
  }
  assert {
    condition     = var.jump_vm == null
    error_message = "Null must preserve the disabled jump VM configuration."
  }
}

run "reject_production_jump_vm" {
  command = plan
  variables {
    environment = "prod"
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.98.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_agent_subnet_overlap" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.64.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_private_endpoint_subnet_overlap" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.80.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_p3_ingestion_overlap" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.96.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_p3_processing_overlap" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.97.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_outside_vnet" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "192.168.10.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_host_bits" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.98.1/27"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_undersized_subnet" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "validation-net"
      subnet_address_prefix = "10.63.98.0/30"
    }
  }
  expect_failures = [var.jump_vm]
}

run "reject_duplicate_subnet_name" {
  command = plan
  variables {
    jump_vm = {
      name                  = "validation-vm"
      subnet_name           = "wu3-ai-foundry-pe-dev-net"
      subnet_address_prefix = "10.63.98.0/27"
    }
  }
  expect_failures = [var.jump_vm]
}
