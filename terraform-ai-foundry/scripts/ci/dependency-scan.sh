#!/usr/bin/env bash
set -euo pipefail
umask 077

version=0.76.1
sha256=c7cbe3137fb8a48a17574bede3dd6beb16742d1e9772929940fc90082c39d9c0
tools=.terraform/ci/tools
reports=.terraform/ci/reports/dependencies
mkdir -p "$tools" "$reports"
archive="$tools/trivy.tar.gz"
curl --fail --silent --show-error --location --retry 3 \
  "https://github.com/aquasecurity/trivy/releases/download/v${version}/trivy_${version}_Linux-64bit.tar.gz" \
  --output "$archive"
echo "$sha256  $archive" | sha256sum --check --status
tar -xzf "$archive" -C "$tools" trivy
trivy="$tools/trivy"

[[ -d .terraform/providers ]] || { echo "::error::Initialize Terraform before dependency scanning."; exit 1; }
provider_count=$(find -L .terraform/providers -type f -name 'terraform-provider-*' | wc -l)
if (( provider_count == 0 )); then
  echo "::error::No installed provider binaries found."
  exit 1
fi
common=(--scanners vuln --pkg-types library --format json --list-all-pkgs
  --offline-scan --disable-telemetry --skip-version-check --ignorefile /dev/null
  --cache-dir .terraform/ci/trivy-cache)
"$trivy" rootfs "${common[@]}" --output "$reports/providers.json" .terraform/providers
"$trivy" fs "${common[@]}" --include-dev-deps --skip-dirs .terraform --skip-dirs .git \
  --output "$reports/manifests.json" .

scanned_count=$(jq '[.Results[]? | select(.Type == "gobinary") | select((.Packages | length) > 0)] | length' "$reports/providers.json")
if (( scanned_count != provider_count )); then
  echo "::error::Incomplete provider inventory: $scanned_count of $provider_count binaries."
  exit 1
fi
manifest_count=0
while IFS= read -r -d '' manifest; do
  if [[ "${manifest##*/}" == package.json ]]; then
    jq -e 'type == "object"' "$manifest" > /dev/null \
      || { echo "::error::Invalid package manifest: $manifest"; exit 1; }
    dependencies=$(jq '[.dependencies // {}, .devDependencies // {}, .optionalDependencies // {}, .peerDependencies // {}] | map(length) | add' "$manifest")
    if (( dependencies == 0 )); then continue; fi
  elif [[ "${manifest##*/}" == requirements*.txt ]]; then
    if ! grep -Eq '^[[:space:]]*[^#[:space:]]' "$manifest"; then continue; fi
  fi
  manifest_count=$((manifest_count + 1))
done < <(find . -type d \( -name .terraform -o -name .git \) -prune -o \
  -type f \( -name package.json -o -name 'requirements*.txt' -o -name pyproject.toml \) -print0)
package_count=$(jq '[.Results[]?.Packages[]?] | length' "$reports/manifests.json")
provider_findings=$(jq '[.Results[]?.Vulnerabilities[]?] | length' "$reports/providers.json")
app_findings=$(jq '[.Results[]?.Vulnerabilities[]?] | length' "$reports/manifests.json")
findings=$((provider_findings + app_findings))
{
  echo "### Dependency vulnerability scan"
  echo "- Scanner: Trivy $version (local scan; no source upload or telemetry)."
  echo "- Provider binaries inventoried: $scanned_count."
  echo "- Application/tool manifests present: $manifest_count; packages recognized: $package_count."
  echo "- Vulnerabilities, all severities including unfixed: $findings (provider binaries $provider_findings; application/tool dependencies $app_findings)."
} > "$reports/report.md"
cat "$reports/report.md" >> "$GITHUB_STEP_SUMMARY"
if (( manifest_count > 0 && package_count == 0 )); then
  echo "::error::Manifests exist but no application/tool dependencies were recognized. Supply supported dependency locks/inventory; coverage is not complete."
  exit 1
fi
if (( app_findings > 0 )); then
  echo "::error::Application/tool dependency vulnerabilities found. Review the restricted report; no blanket ignore or automatic exception is applied."
  exit 1
fi
if (( provider_findings > 0 )); then
  # Provider binaries run only on the CI runner and cannot be patched here; findings stay visible but do not block.
  echo "::warning::$provider_findings provider-binary vulnerability occurrences are reported but non-blocking. Track upstream provider releases."
fi
