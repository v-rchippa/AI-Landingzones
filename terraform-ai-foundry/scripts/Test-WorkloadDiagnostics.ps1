[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path ([System.IO.Path]::GetTempPath()) "foundry-diagnostics-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path (Join-Path $fixture 'tests'), (Join-Path $fixture 'workspace') -Force

try {
    Copy-Item -LiteralPath (Join-Path $root 'diagnostics.tf') -Destination $fixture
    Copy-Item -LiteralPath (Join-Path $root '.terraform.lock.hcl') -Destination $fixture
    Copy-Item -LiteralPath (Join-Path $root 'scripts\tests\workload-diagnostics.tftest.hcl') -Destination (Join-Path $fixture 'tests')
    $variableSource = Get-Content -LiteralPath (Join-Path $root 'variables.tf') -Raw
    $names = @(
        'subscription_id', 'resource_group_name', 'environment',
        'ai_search_name', 'enable_ai_search', 'key_vault_name', 'enable_key_vault',
        'cosmos_db_name', 'enable_cosmos_db', 'storage_account_name', 'enable_storage_account'
    )
    $definitions = foreach ($name in $names) {
        $match = [regex]::Match($variableSource, '(?ms)^variable "' + [regex]::Escape($name) + '" \{.*?^\}')
        if (-not $match.Success) { throw "Cannot find root variable declaration for $name." }
        $match.Value
    }
    Set-Content -LiteralPath (Join-Path $fixture 'inputs.tf') -Value ($definitions -join "`n`n")
    Set-Content -LiteralPath (Join-Path $fixture 'main.tf') -Value @'
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0, < 5.0"
    }
  }
}
module "ai_foundry_landing_zone" {
  source = "./workspace"
}
'@
    Set-Content -LiteralPath (Join-Path $fixture 'workspace\outputs.tf') -Value @'
output "log_analytics_workspace_id" {
  value = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/test/providers/Microsoft.OperationalInsights/workspaces/test"
}
'@

    Push-Location $fixture
    try {
        $initArguments = @('init', '-backend=false', '-input=false', '-no-color')
        $providers = Join-Path $root '.terraform\providers'
        if (Test-Path -LiteralPath $providers) { $initArguments += "-plugin-dir=$providers" }
        & terraform @initArguments
        if ($LASTEXITCODE -ne 0) { throw 'Diagnostics fixture initialization failed.' }
        & terraform test '-no-color'
        if ($LASTEXITCODE -ne 0) { throw 'Workload diagnostics tests failed.' }
    }
    finally { Pop-Location }
}
finally {
    if ($IsWindows) {
        $prefix = $fixture + [IO.Path]::DirectorySeparatorChar
        $providers = Get-CimInstance Win32_Process | Where-Object {
            $_.ExecutablePath -and $_.ExecutablePath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
        }
        foreach ($provider in $providers) { Stop-Process -Id $provider.ProcessId -ErrorAction Stop }
    }
    Remove-Item -LiteralPath $fixture -Recurse -Force
}
