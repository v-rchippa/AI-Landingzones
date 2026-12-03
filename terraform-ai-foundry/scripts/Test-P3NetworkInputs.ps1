[CmdletBinding()]
param(
    [ValidateSet('dev', 'qa')]
    [string]$Environment = 'dev'
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path ([System.IO.Path]::GetTempPath()) ("foundry-p3-inputs-" + [guid]::NewGuid())
$previousDataDir = $env:TF_DATA_DIR

try {
    New-Item -ItemType Directory -Path (Join-Path $fixture 'tests') -Force | Out-Null
    Copy-Item (Join-Path $repo 'variables.tf') $fixture
    $workload = Get-Content (Join-Path $repo 'workload-network.tf') -Raw
    $resourceStart = $workload.IndexOf('resource "azurerm_subnet"', [System.StringComparison]::Ordinal)
    if ($resourceStart -lt 0) { throw 'Cannot find the workload subnet variable declaration boundary.' }
    Set-Content (Join-Path $fixture 'workload-variables.tf') $workload.Substring(0, $resourceStart)
    Copy-Item (Join-Path $repo 'p3-nsg.tf') $fixture
    $network = Get-Content (Join-Path $repo 'p3-network.tf') -Raw
    $localsStart = $network.IndexOf("locals {", [System.StringComparison]::Ordinal)
    if ($localsStart -lt 0) { throw 'Cannot find the P3 variable declaration boundary.' }
    Set-Content (Join-Path $fixture 'p3-variables.tf') $network.Substring(0, $localsStart)
    Set-Content (Join-Path $fixture 'subnets.tf') @'
locals {
  p3_hosting_subnets = var.p3_hosting_subnets == null ? {} : {
    ingestion  = var.p3_hosting_subnets.ingestion
    processing = var.p3_hosting_subnets.processing
  }
}
'@
    if ($Environment -eq 'qa') {
        Copy-Item (Join-Path $PSScriptRoot 'tests\qa-inputs.tftest.hcl') (Join-Path $fixture 'tests')
    }
    else {
        Copy-Item (Join-Path $PSScriptRoot 'tests\p3-nsg.tftest.hcl') (Join-Path $fixture 'tests')
        Copy-Item (Join-Path $PSScriptRoot 'tests\jump-vm.tftest.hcl') (Join-Path $fixture 'tests')
    }
    $foundryVariables = Get-Content (Join-Path $repo 'modules\avm-ptn-aiml-ai-foundry\variables.tf') -Raw
    $diagnostics = [regex]::Match($foundryVariables, '(?ms)^variable "diagnostic_settings" \{.*?(?=^variable "|\z)')
    if (-not $diagnostics.Success) { throw 'Cannot find the Foundry diagnostic settings variable.' }
    Set-Content (Join-Path $fixture 'diagnostic-settings.tf') $diagnostics.Value
    Copy-Item (Join-Path $PSScriptRoot 'tests\diagnostic-settings.tftest.hcl') (Join-Path $fixture 'tests')
    $env:TF_DATA_DIR = Join-Path $fixture '.terraform'
    & terraform "-chdir=$fixture" init -backend=false -input=false
    if ($LASTEXITCODE -ne 0) { throw 'Foundry network input fixture initialization failed.' }
    & terraform "-chdir=$fixture" test "-var-file=$(Join-Path $repo "environments\$Environment\terraform.tfvars")"
    if ($LASTEXITCODE -ne 0) { throw "Foundry $Environment network input tests failed." }
}
finally {
    $env:TF_DATA_DIR = $previousDataDir
    if (Test-Path -LiteralPath $fixture) {
        Remove-Item -LiteralPath $fixture -Recurse -Force
    }
}
