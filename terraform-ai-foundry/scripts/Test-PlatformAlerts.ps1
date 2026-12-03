[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path ([System.IO.Path]::GetTempPath()) "platform-alerts-$([guid]::NewGuid().ToString('N'))"
$null = New-Item -ItemType Directory -Path (Join-Path $fixture 'tests'), (Join-Path $fixture 'landing-zone') -Force
try {
    Copy-Item -LiteralPath (Join-Path $root 'platform-alerts.tf'), (Join-Path $root '.terraform.lock.hcl') -Destination $fixture
    Copy-Item -LiteralPath (Join-Path $root 'scripts\tests\platform-alerts.tftest.hcl') -Destination (Join-Path $fixture 'tests')
    $variableSource = Get-Content -LiteralPath (Join-Path $root 'variables.tf') -Raw
    $definitions = foreach ($name in @('subscription_id', 'resource_group_name', 'tags')) {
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
locals {
  tags = var.tags
}
module "ai_foundry_landing_zone" {
  source = "./landing-zone"
}
module "ai_gateway_landing_zone" {
  source = "./landing-zone"
}
'@
    Set-Content -LiteralPath (Join-Path $fixture 'landing-zone\main.tf') -Value ''
    Push-Location $fixture
    try {
        $initArguments = @('init', '-backend=false', '-input=false', '-no-color')
        $providers = Join-Path $root '.terraform\providers'
        if (Test-Path -LiteralPath $providers) { $initArguments += "-plugin-dir=$providers" }
        & terraform @initArguments
        if ($LASTEXITCODE -ne 0) { throw 'Platform alerts fixture initialization failed.' }
        & terraform test '-no-color'
        if ($LASTEXITCODE -ne 0) { throw 'Platform alerts tests failed.' }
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
