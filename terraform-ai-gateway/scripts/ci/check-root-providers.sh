#!/usr/bin/env bash
# Offline guard: root azurerm resources/data without an explicit provider need a root default azurerm provider.
# Mocked Terraform tests and `terraform validate` do not catch a missing default, but a real plan fails.
set -euo pipefail

root=${1:-.}
shopt -s nullglob
files=("$root"/*.tf)
(( ${#files[@]} > 0 )) || { echo "::error::No Terraform files found in $root."; exit 1; }

implicit=$(awk '
  /^(resource|data)[[:space:]]+"azurerm_/ { name = $0; explicit = 0; inblock = 1; next }
  inblock && /^[[:space:]]*provider[[:space:]]*=/ { explicit = 1 }
  inblock && /^}/ { if (!explicit) print FILENAME ": " name; inblock = 0 }
' "${files[@]}")

if [[ -z "$implicit" ]]; then
  echo "PASS: every root azurerm resource/data block names its provider."
  exit 0
fi

has_default=$(awk '
  /^provider[[:space:]]+"azurerm"[[:space:]]*\{/ { inblock = 1; alias = 0; next }
  inblock && /^[[:space:]]*alias[[:space:]]*=/ { alias = 1 }
  inblock && /^}/ { if (!alias) found = 1; inblock = 0 }
  END { print found + 0 }
' "${files[@]}")

if [[ "$has_default" != 1 ]]; then
  echo "::error::Root azurerm blocks use the implicit default provider, but the root defines no non-aliased provider \"azurerm\" block (plan fails with 'features is required'):"
  echo "$implicit"
  exit 1
fi
echo "PASS: root default azurerm provider covers implicit azurerm blocks."
