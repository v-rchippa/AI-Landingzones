[CmdletBinding()]
param(
  [Parameter(Position = 0)]
  [ValidateSet("dev")]
  [string]$Environment = "dev",

  [Parameter(Position = 1)]
  [ValidateSet("validate", "plan")]
  [string]$Action = "validate"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$tfvars = Join-Path $root "environments/$Environment/terraform.tfvars"
$backend = Join-Path $root "environments/$Environment/backend.hcl"

Push-Location $root
try {
  terraform fmt -check -recursive
  if ($LASTEXITCODE -ne 0) { throw "terraform fmt failed" }

  if ($Action -eq "validate") {
    terraform init -backend=false
    if ($LASTEXITCODE -ne 0) { throw "terraform init failed" }
    terraform validate
    if ($LASTEXITCODE -ne 0) { throw "terraform validate failed" }
    return
  }

  $configuration = (Get-Content $tfvars, $backend -Raw) -join "`n"
  if ($configuration -match "00000000-0000-0000-0000-000000000000|REPLACE") {
    throw "Replace all subscription, naming, ownership, classification, endpoint, and backend placeholders before planning."
  }

  terraform init -reconfigure -backend-config=$backend
  if ($LASTEXITCODE -ne 0) { throw "terraform init failed" }
  terraform validate
  if ($LASTEXITCODE -ne 0) { throw "terraform validate failed" }
  terraform plan -var-file=$tfvars -out=".terraform/$Environment.tfplan"
  if ($LASTEXITCODE -ne 0) { throw "terraform plan failed" }
}
finally {
  Pop-Location
}
