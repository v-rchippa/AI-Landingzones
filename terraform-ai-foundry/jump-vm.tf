resource "azurerm_network_security_group" "jump_vm" {
  count = var.jump_vm == null ? 0 : 1

  name                = "${var.jump_vm.name}-nic-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = local.tags

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  depends_on = [module.ai_foundry_landing_zone]
}

module "jump_vm" {
  source  = "Azure/avm-res-compute-virtualmachine/azurerm"
  version = "0.20.0"
  count   = var.jump_vm == null ? 0 : 1

  name                = var.jump_vm.name
  location            = var.location
  resource_group_name = var.resource_group_name
  sku_size            = var.jump_vm.sku
  zone                = null
  os_type             = "Linux"
  enable_telemetry    = var.enable_telemetry
  tags                = local.tags

  source_image_reference = {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "24.04.202610210"
  }

  os_disk = {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 32
  }

  account_credentials = {
    password_authentication_disabled = true
  }

  network_interfaces = {
    primary = {
      name = "${var.jump_vm.name}-nic"
      ip_configurations = {
        primary = {
          name                          = "primary"
          private_ip_subnet_resource_id = "${module.ai_foundry_landing_zone.virtual_network.resource_id}/subnets/${var.jump_vm.subnet_name}"
          create_public_ip_address      = false
        }
      }
      network_security_groups = {
        validation = {
          network_security_group_resource_id = azurerm_network_security_group.jump_vm[0].id
        }
      }
    }
  }

  depends_on = [module.ai_foundry_landing_zone]
}

output "jump_vm" {
  description = "Non-secret Dev validation VM details. Null when disabled. Run Command requires VM-agent connectivity and appropriate operator RBAC."
  value = var.jump_vm == null ? null : {
    name               = module.jump_vm[0].name
    resource_id        = module.jump_vm[0].resource_id
    private_ip_address = module.jump_vm[0].virtual_machine_azurerm.private_ip_address
    subnet_name        = var.jump_vm.subnet_name
  }
}
