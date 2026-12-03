#!/usr/bin/env bash
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
fixture="$PWD/.terraform/ci/test-controls-$$"
mkdir -p "$fixture/bin"
trap 'rm -rf "$fixture"' EXIT
export PATH="$fixture/bin:$PATH"
export ARM_CLIENT_ID=test-client ARM_TENANT_ID=test-tenant ARM_SUBSCRIPTION_ID=test-subscription
export MOCK_INIT=0 MOCK_STATE=0 MOCK_EMPTY=0 MOCK_PLAN=0 MOCK_SHOW=0 MOCK_SCAN=0 MOCK_FINDINGS=0 MOCK_APP_FINDINGS=0 MOCK_INVENTORY=1
export GITHUB_STEP_SUMMARY="$fixture/summary.md"
export GITHUB_OUTPUT="$fixture/output.env"
export MOCK_CALLS="$fixture/calls.txt"

cat > "$fixture/bin/terraform" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$MOCK_CALLS"
case "$1" in
  init)
    [[ "${ARM_RESOURCE_PROVIDER_REGISTRATIONS:-}" == none ]] || exit 99
    exit "$MOCK_INIT" ;;
  state)
    if (( MOCK_STATE != 0 )); then exit "$MOCK_STATE"; fi
    if (( MOCK_EMPTY == 0 )); then echo 'azurerm_resource_group.test'; fi ;;
  workspace) echo "$MOCK_WORKSPACE" ;;
  plan)
    echo 'SECRET_SENTINEL: simulated Terraform diagnostics'
    for arg in "$@"; do case "$arg" in -out=*) echo 'SECRET_SENTINEL' > "${arg#-out=}" ;; esac; done
    exit "$MOCK_PLAN" ;;
  show)
    if (( MOCK_SHOW == 2 )); then echo 'SECRET_SENTINEL invalid JSON'; exit 0; fi
    if (( MOCK_SHOW != 0 )); then exit "$MOCK_SHOW"; fi
    cat <<'JSON'
{"resource_drift":[
  {"address":"azurerm_virtual_network.test","change":{"actions":["update"],"before":{"dns_servers":["SECRET_SENTINEL_before"],"tags":{},"removed":null,"shape":[]},"after":{"dns_servers":["SECRET_SENTINEL_after","SECRET_SENTINEL_added"],"tags":{"owner":"SECRET_SENTINEL"},"added":null,"shape":{}}}},
  {"address":"azapi_resource.test","change":{"actions":["update"],"before":{"body":{"SECRET_SENTINEL":"before"}},"after":{"body":{"SECRET_SENTINEL":"after"}},"before_sensitive":{"body":true},"after_sensitive":{"body":true}}},
  {"address":"azurerm_resource_group.deleted","change":{"actions":["delete"],"before":{"name":"SECRET_SENTINEL"},"after":null}}
],"output_changes":{"changed_output":{"actions":["update"],"before":"SECRET_SENTINEL_before","after":"SECRET_SENTINEL_after","before_sensitive":true,"after_sensitive":true},"unchanged_output":{"actions":["no-op"]}}}
JSON
    ;;
  *) exit 99 ;;
esac
STUB
cat > "$fixture/bin/curl" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
cat > "$fixture/bin/sha256sum" <<'STUB'
#!/usr/bin/env bash
cat > /dev/null
exit 0
STUB
cat > "$fixture/bin/tar" <<'STUB'
#!/usr/bin/env bash
mkdir -p .terraform/ci/tools
cat > .terraform/ci/tools/trivy <<'SCANNER'
#!/usr/bin/env bash
if (( MOCK_SCAN != 0 )); then exit "$MOCK_SCAN"; fi
mode="$1"
output=
while (( $# )); do
  case "$1" in --output) output="$2"; shift ;; esac
  shift
done
if [[ "$mode" == fs ]]; then
  jq -n --argjson findings "$MOCK_APP_FINDINGS" \
    '{Results: (if $findings > 0 then [{Type: "pip", Packages: [{Name: "example"}], Vulnerabilities: [range($findings) | {VulnerabilityID: "APP-TEST"}]}] else [] end)}' > "$output"
  exit 0
fi
jq -n --argjson count "$MOCK_INVENTORY" --argjson findings "$MOCK_FINDINGS" \
  '{Results: [range($count) | {Type: "gobinary", Packages: [{Name: "example"}], Vulnerabilities: [range($findings) | {VulnerabilityID: "TEST"}]}]}' > "$output"
SCANNER
chmod +x .terraform/ci/tools/trivy
STUB
chmod +x "$fixture/bin/"*
cd "$fixture"
mkdir -p environments/dev .terraform/providers
touch .terraform/providers/terraform-provider-test
echo 'test = true' > environments/dev/terraform.tfvars

check_result() {
  local expected="$1" actual="$2" label="$3"
  if [[ "$actual" != "$expected" ]]; then
    echo "FAIL: $label (expected $expected; got $actual)"
    cat output.log
    exit 1
  fi
  echo "PASS: $label"
}
for target in foundry:dev gateway:dev; do
  IFS=: read -r kind environment <<< "$target"
  mkdir -p "environments/$environment"
  echo 'test = true' > "environments/$environment/terraform.tfvars"
  account="sttest${kind}${environment}"
  export STATE_RESOURCE_GROUP="rg-terraform-state-$environment" STATE_STORAGE_ACCOUNT="$account"
  if [[ "$kind" == foundry ]]; then key="ai-foundry/$environment.tfstate"
  else key="ai-gateway/$environment.tfstate"; fi
  backend="environments/$environment/backend.hcl"
  cat > "$backend" <<BACKEND
subscription_id = "test-$environment-subscription"
resource_group_name = "rg-terraform-state-$environment"
storage_account_name = "$account"
container_name = "tfstate"
key = "$key"
use_azuread_auth = true
BACKEND
  cp "$backend" expected-backend.hcl
  for scenario in clean drift plan-error init-error state-error show-error invalid-json empty-state missing-oidc missing-oidc-mode placeholder-backend wrong-backend wrong-account wrong-key wrong-subscription workspace active-workspace; do
    export MOCK_INIT=0 MOCK_STATE=0 MOCK_EMPTY=0 MOCK_PLAN=0 MOCK_SHOW=0
    export ARM_CLIENT_ID=test-client TF_WORKSPACE=default
    export ARM_USE_OIDC=true MOCK_WORKSPACE=default
    export ARM_SUBSCRIPTION_ID="test-$environment-subscription"
    expected=1
    status=ERROR
    case "$scenario" in
      clean) expected=0; status=CLEAN ;;
      drift) MOCK_PLAN=2; status=DRIFT ;;
      plan-error) MOCK_PLAN=1 ;;
      init-error) MOCK_INIT=1 ;;
      state-error) MOCK_STATE=1 ;;
      show-error) MOCK_PLAN=2; MOCK_SHOW=1 ;;
      invalid-json) MOCK_PLAN=2; MOCK_SHOW=2 ;;
      empty-state) MOCK_EMPTY=1 ;;
      missing-oidc) ARM_CLIENT_ID= ;;
      missing-oidc-mode) ARM_USE_OIDC=false ;;
      placeholder-backend) sed -i "s/test-$environment-subscription/00000000-0000-0000-0000-000000000000/" "$backend" ;;
      wrong-backend) sed -i "s/rg-terraform-state-$environment/rg-terraform-state-wrong/" "$backend" ;;
      wrong-account) sed -i "s/$account/sttestwrong/" "$backend" ;;
      wrong-key) sed -i 's|^key = .*|key = "ai-wrong/prod.tfstate"|' "$backend" ;;
      wrong-subscription) ARM_SUBSCRIPTION_ID=wrong-subscription ;;
      workspace) TF_WORKSPACE=prod ;;
      active-workspace) MOCK_WORKSPACE=prod ;;
    esac
    : > "$MOCK_CALLS"
    code=0
    bash "$scripts/detect-drift.sh" "$kind" "$environment" > output.log 2>&1 || code=$?
    check_result "$expected" "$code" "$kind/$environment/$scenario"
    grep -q "### $environment drift detection: $status" .terraform/ci/reports/drift/report.md
    if [[ "$scenario" == drift ]]; then
      for text in 'Resource drift entries: 3. Output changes: 1.' \
        'azurerm_virtual_network.test' 'dns_servers[0]' 'dns_servers[1]' 'tags.owner' \
        'added' 'removed' 'shape' 'azapi_resource.test' 'body (sensitive; values hidden)' \
        'azurerm_resource_group.deleted' 'delete' 'changed_output'; do
        grep -Fq "$text" .terraform/ci/reports/drift/report.md
        grep -Fq "$text" output.log
        grep -Fq "$text" "$GITHUB_STEP_SUMMARY"
      done
      if grep -Fq unchanged_output .terraform/ci/reports/drift/report.md; then
        echo "FAIL: unchanged output reported as drift"; exit 1
      fi
    fi
    [[ ! -d .terraform/ci/private ]]
    if grep -Rq SECRET_SENTINEL .terraform/ci/reports/drift output.log "$GITHUB_STEP_SUMMARY"; then
      echo "FAIL: raw Terraform output leaked"; exit 1
    fi
    if grep -Eq 'apply|refresh |force-unlock|-lock=false' "$MOCK_CALLS"; then
      echo "FAIL: unsafe Terraform operation"; exit 1
    fi
    if [[ "$scenario" == clean || "$scenario" == drift || "$scenario" == plan-error ]]; then
      grep -q -- '-refresh-only -input=false -lock=true -lock-timeout=5m -detailed-exitcode' "$MOCK_CALLS"
      grep -q -- "-backend-config=environments/$environment/backend.hcl" "$MOCK_CALLS"
      grep -q -- "-var-file=environments/$environment/terraform.tfvars" "$MOCK_CALLS"
    fi
    cp expected-backend.hcl "$backend"
  done
done
for environment in qa prod test ../dev; do
  : > "$MOCK_CALLS"
  code=0
  bash "$scripts/detect-drift.sh" gateway "$environment" > output.log 2>&1 || code=$?
  check_result 1 "$code" "drift/unsupported-environment/$environment"
  [[ ! -s "$MOCK_CALLS" ]]
done
awk '
  $0 == "      - name: Reject unsupported drift environments" { step = 1; next }
  step && /^        run: \|/ { body = 1; next }
  step && body {
    if ($0 ~ /^          /) { sub(/^          /, ""); print }
    else { exit }
  }
' "$scripts/../../.github/workflows/terraform.yml" > check-drift-environment.sh
[[ -s check-drift-environment.sh ]]
for environment in dev qa prod test; do
  expected=1
  if [[ "$environment" == dev ]]; then expected=0; fi
  code=0
  REQUEST_ENVIRONMENT="$environment" bash check-drift-environment.sh > output.log 2>&1 || code=$?
  check_result "$expected" "$code" "drift/workflow-environment/$environment"
done
# Exercise the exact script used by the protected apply job, not the scheduled drift job.
awk '
  $0 == "      - name: Detect state drift before apply" { step = 1; next }
  step && /^        run: \|/ { body = 1; next }
  step && body {
    if ($0 ~ /^          /) {
      sub(/^          /, "")
      gsub(/[$][{][{] inputs[.]environment [}][}]/, "qa")
      print
    }
    else if ($0 ~ /^[[:space:]]*$/) { print "" }
    else { exit }
  }
' "$scripts/../../.github/workflows/terraform.yml" > check-apply-drift.sh
[[ -s check-apply-drift.sh ]]
for scenario in clean drift plan-error state-error empty-state; do
  export MOCK_STATE=0 MOCK_EMPTY=0 MOCK_PLAN=0
  expected=1
  case "$scenario" in
    clean) expected=0 ;;
    drift) MOCK_PLAN=2 ;;
    plan-error) MOCK_PLAN=1 ;;
    state-error) MOCK_STATE=1 ;;
    empty-state) MOCK_EMPTY=1; expected=0 ;;
  esac
  : > "$MOCK_CALLS"
  code=0
  bash check-apply-drift.sh > output.log 2>&1 || code=$?
  check_result "$expected" "$code" "apply-drift/$scenario"
  if grep -q '^apply' "$MOCK_CALLS"; then
    echo "FAIL: drift verification invoked apply"; exit 1
  fi
done
for scenario in clean vulnerabilities app-vulnerabilities mixed-vulnerabilities scanner-error incomplete-inventory missing-providers unrecognized-manifest empty-manifest; do
  export MOCK_SCAN=0 MOCK_FINDINGS=0 MOCK_APP_FINDINGS=0 MOCK_INVENTORY=1
  touch .terraform/providers/terraform-provider-test
  rm -f package.json "$GITHUB_OUTPUT"
  expected=1
  case "$scenario" in
    clean) expected=0 ;;
    vulnerabilities) MOCK_FINDINGS=1; expected=0 ;;
    app-vulnerabilities) MOCK_APP_FINDINGS=1 ;;
    mixed-vulnerabilities) MOCK_FINDINGS=1; MOCK_APP_FINDINGS=1 ;;
    scanner-error) MOCK_SCAN=1 ;;
    incomplete-inventory) MOCK_INVENTORY=0 ;;
    missing-providers) rm .terraform/providers/terraform-provider-test ;;
    unrecognized-manifest) echo '{"dependencies":{"example":"1.0.0"}}' > package.json ;;
    empty-manifest) echo '{}' > package.json; expected=0 ;;
  esac
  code=0
  bash "$scripts/dependency-scan.sh" > output.log 2>&1 || code=$?
  check_result "$expected" "$code" "dependencies/$scenario"
done
for scenario in explicit-provider default-provider missing-default; do
  rm -rf provider-fixture && mkdir provider-fixture
  expected=0
  case "$scenario" in
    explicit-provider)
      printf 'resource "azurerm_monitor_action_group" "a" {\n  provider = azurerm.foundry\n  name = "a"\n}\n' > provider-fixture/main.tf ;;
    default-provider)
      printf 'resource "azurerm_monitor_action_group" "a" {\n  name = "a"\n}\n' > provider-fixture/main.tf
      printf 'provider "azurerm" {\n  alias = "foundry"\n  features {}\n}\nprovider "azurerm" {\n  features {}\n}\n' > provider-fixture/providers.tf ;;
    missing-default)
      expected=1
      printf 'resource "azurerm_monitor_action_group" "a" {\n  name = "a"\n}\n' > provider-fixture/main.tf
      printf 'provider "azurerm" {\n  alias = "foundry"\n  features {}\n}\n' > provider-fixture/providers.tf ;;
  esac
  code=0
  bash "$scripts/check-root-providers.sh" provider-fixture > output.log 2>&1 || code=$?
  check_result "$expected" "$code" "root-providers/$scenario"
done
