[CmdletBinding()]
param(
    [ValidateSet('dev', 'qa')]
    [string]$Environment = 'dev'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path ([System.IO.Path]::GetTempPath()) ("foundry-workload-network-" + [guid]::NewGuid())
$previousDataDir = $env:TF_DATA_DIR

try {
    New-Item -ItemType Directory -Path (Join-Path $fixture 'tests'), (Join-Path $fixture 'landing-zone') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'workload-network.tf'), (Join-Path $root 'variables.tf'), (Join-Path $root '.terraform.lock.hcl') -Destination $fixture
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot "tests\$(if ($Environment -eq 'qa') { 'workload-network-qa' } else { 'workload-network' }).tftest.hcl") -Destination (Join-Path $fixture 'tests')
    $network = Get-Content -LiteralPath (Join-Path $root 'p3-network.tf') -Raw
    $localsStart = $network.IndexOf('locals {', [System.StringComparison]::Ordinal)
    if ($localsStart -lt 0) { throw 'Cannot find the P3 variable declaration boundary.' }
    Set-Content -LiteralPath (Join-Path $fixture 'p3-variables.tf') -Value $network.Substring(0, $localsStart)
    Set-Content -LiteralPath (Join-Path $fixture 'main.tf') -Value @'
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}
locals {
  tags = merge({
    Environment = var.environment
    ManagedBy   = "Terraform"
    Workload    = "AI-Foundry"
  }, var.tags)
}
module "ai_foundry_landing_zone" {
  source = "./landing-zone"
}
'@
    Set-Content -LiteralPath (Join-Path $fixture 'landing-zone\outputs.tf') -Value @'
output "fixture" {
  value = "No Azure resources are created by this fixture."
}
'@
    $env:TF_DATA_DIR = Join-Path $fixture '.terraform'
    $initArguments = @("-chdir=$fixture", 'init', '-backend=false', '-input=false', '-no-color')
    $providers = Join-Path $root '.terraform\providers'
    if (Test-Path -LiteralPath $providers) { $initArguments += "-plugin-dir=$providers" }
    & terraform @initArguments
    if ($LASTEXITCODE -ne 0) { throw 'Workload network fixture initialization failed.' }
    & terraform "-chdir=$fixture" validate -no-color
    if ($LASTEXITCODE -ne 0) { throw 'Workload network fixture validation failed.' }
    & terraform "-chdir=$fixture" test -no-color "-var-file=$(Join-Path $root "environments\$Environment\terraform.tfvars")"
    if ($LASTEXITCODE -ne 0) { throw 'Workload network tests failed.' }
}
finally {
    $env:TF_DATA_DIR = $previousDataDir
    if (Test-Path -LiteralPath $fixture) {
        Remove-Item -LiteralPath $fixture -Recurse -Force
    }
}
