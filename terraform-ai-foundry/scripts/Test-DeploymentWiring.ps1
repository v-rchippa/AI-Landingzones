[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path ([IO.Path]::GetTempPath()) "foundry-wiring-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path (Join-Path $fixture 'tests') -Force

try {
    $moduleManifest = Get-Content -LiteralPath (Join-Path $root '.terraform\modules\modules.json') -Raw | ConvertFrom-Json
    foreach ($entry in @(
        @{ Key = 'ai_foundry_landing_zone.foundry_ptn.key_vault'; Destination = 'key-vault'; File = 'modules\avm-ptn-aiml-ai-foundry\main.byor.tf'; Block = 'key_vault' },
        @{ Key = 'ai_foundry_landing_zone.fw_pip'; Destination = 'firewall-ip'; File = 'modules\terraform-azurerm-avm-ptn-aiml-landing-zone\main.networking.tf'; Block = 'fw_pip' },
        @{ Key = 'ai_foundry_landing_zone.log_analytics_workspace'; Destination = 'log-analytics'; File = 'modules\terraform-azurerm-avm-ptn-aiml-landing-zone\main.monitoring.tf'; Block = 'log_analytics_workspace' }
    )) {
        $installed = @($moduleManifest.Modules | Where-Object Key -EQ $entry.Key)
        if ($installed.Count -ne 1) { throw "Run terraform init first; module $($entry.Key) is unavailable." }
        Copy-Item -LiteralPath (Join-Path $root $installed[0].Dir) -Destination (Join-Path $fixture $entry.Destination) -Recurse
        $source = Get-Content -LiteralPath (Join-Path $root $entry.File) -Raw
        $match = [regex]::Match($source, '(?ms)^module "' + $entry.Block + '" \{.*?^\}')
        if (-not $match.Success) { throw "Cannot find module block $($entry.Block)." }
        $block = $match.Value -replace '(?m)^  source\s*=.*$', ('  source = "./' + $entry.Destination + '"')
        $block = $block -replace '(?m)^  version\s*=.*\r?\n', ''
        Set-Content -LiteralPath (Join-Path $fixture "$($entry.Block).tf") -Value $block
    }
    Set-Content -LiteralPath (Join-Path $fixture 'key-vault\test-output.tf') -Value @'
output "test_sku" {
  value = azurerm_key_vault.this.sku_name
}
'@
    $source = Get-Content -LiteralPath (Join-Path $root 'modules\avm-ptn-aiml-ai-foundry\variables.byor.tf') -Raw
    $match = [regex]::Match($source, '(?ms)^variable "key_vault_definition" \{.*?^\}')
    if (-not $match.Success) { throw 'Cannot find Key Vault definition variable.' }
    Set-Content -LiteralPath (Join-Path $fixture 'key-vault-input.tf') -Value $match.Value
    Copy-Item -LiteralPath (Join-Path $root 'modules\terraform-azurerm-avm-ptn-aiml-landing-zone\variables.monitoring.tf') -Destination (Join-Path $fixture 'monitoring-input.tf')
    Set-Content -LiteralPath (Join-Path $fixture 'log-analytics\test-output.tf') -Value @'
output "test_public_access" {
  value = {
    ingestion = azurerm_log_analytics_workspace.this.internet_ingestion_enabled
    query     = azurerm_log_analytics_workspace.this.internet_query_enabled
  }
}
'@
    Copy-Item -LiteralPath (Join-Path $root '.terraform.lock.hcl') -Destination $fixture
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'tests\deployment-wiring.tftest.hcl') -Destination (Join-Path $fixture 'tests')
    Set-Content -LiteralPath (Join-Path $fixture 'main.tf') -Value @'
terraform {
  required_providers {
    azurerm = { source = "hashicorp/azurerm" }
    azapi   = { source = "Azure/azapi" }
    modtm   = { source = "Azure/modtm" }
    random  = { source = "hashicorp/random" }
    time    = { source = "hashicorp/time" }
  }
}
variable "location" { default = "westus3" }
variable "base_name" { default = "test" }
variable "create_byor" { default = true }
variable "create_private_endpoints" { default = false }
variable "private_endpoint_subnet_resource_id" { default = null }
variable "private_endpoints_manage_dns_zone_groups" { default = true }
variable "enable_telemetry" { default = false }
variable "flag_platform_landing_zone" { default = false }
variable "vnet_definition" {
  default = { existing_byo_vnet = {} }
}
variable "firewall_definition" {
  type = object({
    deploy              = bool
    retain_public_ip    = optional(bool, false)
    resource_group_name = optional(string)
    zones               = optional(list(string), [])
  })
  default = { deploy = false }
}
locals {
  tags                       = {}
  resource_group_name        = azurerm_resource_group.this.name
  firewall_name              = "test-firewall"
  log_analytics_workspace_name = "test-law"
  key_vault_role_assignments = { for key, value in var.key_vault_definition : key => value.role_assignments }
}
resource "azurerm_resource_group" "this" {
  name     = "test-rg"
  location = var.location
}
data "azurerm_client_config" "current" {}
resource "random_string" "resource_token" { length = 6 }
'@
    Push-Location $fixture
    try {
        $arguments = @('init', '-backend=false', '-input=false', '-no-color')
        $providers = Join-Path $root '.terraform\providers'
        if (Test-Path -LiteralPath $providers) { $arguments += "-plugin-dir=$providers" }
        & terraform @arguments
        if ($LASTEXITCODE -ne 0) { throw 'Deployment wiring fixture initialization failed.' }
        & terraform test '-no-color'
        if ($LASTEXITCODE -ne 0) { throw 'Deployment wiring tests failed.' }
    }
    finally { Pop-Location }
}
finally {
    if ($IsWindows) {
        $prefix = $fixture + [IO.Path]::DirectorySeparatorChar
        $processes = Get-CimInstance Win32_Process | Where-Object {
            $_.ExecutablePath -and $_.ExecutablePath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
        }
        foreach ($process in $processes) { Stop-Process -Id $process.ProcessId -ErrorAction Stop }
    }
    Remove-Item -LiteralPath $fixture -Recurse -Force
}
