#!/usr/bin/env bash
set -euo pipefail
umask 077
export ARM_RESOURCE_PROVIDER_REGISTRATIONS=none
environment="${2:-dev}"

reports=.terraform/ci/reports/drift
private=.terraform/ci/private
mkdir -p "$reports" "$private"
finish() {
  local status="$1" code="$2" detail="$3"
  {
    echo "### $environment drift detection: $status"
    echo "$detail"
    if [[ "$status" == DRIFT ]]; then tail -n +2 "$reports/changes.md"; fi
    echo "Read-only refresh-only plan: no apply, state refresh write, firewall bootstrap or automatic remediation."
    echo "Requires deployed $environment state, OIDC resource/data-plane reads, backend lease access and approved private DNS/network connectivity."
  } > "$reports/report.md"
  cat "$reports/report.md" | tee -a "$GITHUB_STEP_SUMMARY"
  if (( code != 0 )); then echo "::error::$environment drift check: $status. $detail"; fi
  exit "$code"
}
trap 'finish ERROR 1 "Check did not complete. Verify OIDC, state locks and private/data-plane access. No clean result is asserted."' ERR
trap 'rm -rf "$private"' EXIT

case "$environment" in
  dev) ;;
  *) finish ERROR 1 "Drift detection supports Dev only." ;;
esac
case "${1:-}" in
  foundry) key="ai-foundry/${environment}.tfstate" ;;
  gateway) key="ai-gateway/${environment}.tfstate" ;;
  *) finish ERROR 1 "Expected repository identifier: foundry or gateway." ;;
esac
[[ "${ARM_USE_OIDC:-false}" == true ]] || finish ERROR 1 "$environment drift detection requires ARM_USE_OIDC=true."
for variable in ARM_CLIENT_ID ARM_TENANT_ID ARM_SUBSCRIPTION_ID STATE_RESOURCE_GROUP STATE_STORAGE_ACCOUNT; do
  [[ -n "${!variable:-}" ]] || finish ERROR 1 "Missing $environment OIDC configuration: $variable."
done
backend="environments/$environment/backend.hcl"
tfvars="environments/$environment/terraform.tfvars"
[[ -f "$backend" && -f "$tfvars" ]] || finish ERROR 1 "Committed $environment backend and inputs are required."
if grep -Eq 'REPLACE_|00000000-0000-0000-0000-000000000000' "$backend" "$tfvars"; then
  finish ERROR 1 "$environment backend or inputs still contain deployment placeholders."
fi
read_backend() {
  sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"([^\"]+)\"[[:space:]]*(#.*)?$/\1/p" "$backend"
}
for comparison in \
  "subscription_id|$ARM_SUBSCRIPTION_ID" \
  "resource_group_name|$STATE_RESOURCE_GROUP" \
  "storage_account_name|$STATE_STORAGE_ACCOUNT" \
  "container_name|tfstate" \
  "key|$key"; do
  IFS='|' read -r setting expected <<< "$comparison"
  [[ "$(read_backend "$setting")" == "$expected" ]] || finish ERROR 1 "Unexpected $environment backend setting: $setting."
done
grep -Eq '^[[:space:]]*use_azuread_auth[[:space:]]*=[[:space:]]*true[[:space:]]*(#.*)?$' "$backend" \
  || finish ERROR 1 "$environment backend must use Entra authentication."
[[ "${TF_WORKSPACE:-default}" == default ]] || finish ERROR 1 "Only the default workspace is supported for $environment."

# Raw plans and output can contain credentials and never enter published reports.
terraform init -reconfigure -input=false -lockfile=readonly \
  -backend-config="$backend" > "$private/init.log" 2>&1
terraform workspace show > "$private/workspace.txt" 2> "$private/workspace.log"
[[ "$(cat "$private/workspace.txt")" == default ]] || finish ERROR 1 "The initialized $environment backend is not in the default workspace."
terraform state list > "$private/resources.txt" 2> "$private/state.log"
[[ -s "$private/resources.txt" ]] || finish ERROR 1 "$environment state is empty; no deployed baseline exists."
if terraform plan -refresh-only -input=false -lock=true -lock-timeout=5m \
  -detailed-exitcode -out="$private/drift.tfplan" \
  -var-file="$tfvars" -var="subscription_id=$ARM_SUBSCRIPTION_ID" > "$private/plan.log" 2>&1; then
  plan_exit=0
else
  plan_exit=$?
fi
case "$plan_exit" in
  0) finish CLEAN 0 "Refresh completed against deployed $environment resources; no drift detected." ;;
  2)
    terraform show -json "$private/drift.tfplan" 2> "$private/show.log" \
      | jq -r '
        def safe: tostring | gsub("[\u0000-\u001f\u007f`|<>]"; "?");
        def mask($m; $key):
          if ($m | type) == "object" or ($m | type) == "array" then $m[$key] else false end;
        def format_path($path; $sensitive):
          (reduce $path[] as $part ("";
            if ($part | type) == "number" then . + "[" + ($part | tostring) + "]"
            else . + (if . == "" then "" else "." end) + $part end)
            | if . == "" then "(value)" else . end)
          + (if $sensitive then " (sensitive; values hidden)" else "" end);
        def changed($before; $after; $bs; $as; $path):
          if $before == $after then empty
          elif $bs == true or $as == true then format_path($path; true)
          elif ($before | type) == "object" and ($after | type) == "object" then
            (($before | keys) + ($after | keys) | unique[]) as $key
            | if ($before | has($key)) and ($after | has($key)) then
                changed($before[$key]; $after[$key]; mask($bs; $key); mask($as; $key); $path + [$key])
              else format_path($path + [$key]; any((mask($bs; $key), mask($as; $key)) | ..; . == true)) end
          elif ($before | type) == "array" and ($after | type) == "array" then
            range(0; ([($before | length), ($after | length)] | max)) as $key
            | if $key < ($before | length) and $key < ($after | length) then
                changed($before[$key]; $after[$key]; mask($bs; $key); mask($as; $key); $path + [$key])
              else format_path($path + [$key]; any((mask($bs; $key), mask($as; $key)) | ..; . == true)) end
          else format_path($path; false) end;
        def row($name; $change):
          [changed($change.before; $change.after; $change.before_sensitive; $change.after_sensitive; [])] | unique as $paths
          | "| `" + ($name | safe) + "` | " + ($change.actions | join(", ") | safe) + " | "
            + (if ($paths | length) == 0 then "Attribute paths unavailable; values are not published."
               else $paths | map("`" + (safe) + "`") | join("<br>") end) + " |";
        (.resource_drift // []) as $resources
        | [(.output_changes // {} | to_entries[]) | select(.value.actions != ["no-op"])] as $outputs
        | "Resource drift entries: \($resources | length). Output changes: \($outputs | length).",
          "",
          "#### Resource changes",
          "| Terraform resource address | Refresh action | Changed attribute paths |",
          "| --- | --- | --- |",
          ($resources[] | row(.address // "(address unavailable)"; .change)),
          "",
          "#### Output changes",
          "| Output name | Refresh action | Changed attribute paths |",
          "| --- | --- | --- |",
          ($outputs[] | row(.key; .value)),
          "",
          "Only addresses, actions and attribute paths are shown. Before/after values and raw plans are never published.",
          "Refresh actions describe observed changes against saved state, not an instruction to apply them."
      ' > "$reports/changes.md" 2> "$private/report.log"
    finish DRIFT 1 "$(head -n 1 "$reports/changes.md") Review through the approved plan process; nothing was applied."
    ;;
  *) finish ERROR 1 "Refresh-only plan failed (exit $plan_exit), not a clean result. No firewall rules were changed." ;;
esac
