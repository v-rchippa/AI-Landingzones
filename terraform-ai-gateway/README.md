# Swinerton AI Gateway Landing Zone

Terraform configuration for a governed entry point to AI APIs. Azure API
Management provides routing and policies, with supporting authentication,
usage processing, caching and monitoring services.

This root uses the checked-in
[AI Gateway Landing Zone module](modules/terraform-ai-gateway-landing-zone/README.md).
Foundry is deployed independently by the
[AI Foundry repository](https://github.com/Swinerton/swinerton_ai_foundry);
this configuration connects to its approved endpoints rather than deploying a
second Foundry landing zone.

## What it deploys

| Component | Purpose |
|---|---|
| Resource group, VNet, subnets and NSGs | Gateway networking and traffic controls |
| API Management | AI APIs, backend routing, authentication and enabled gateway policies |
| API Center | API catalog and onboarding when enabled |
| Key Vault and managed identities | Secrets and identity-based service access |
| Cosmos DB | Usage data, pricing and gateway configuration |
| Event Hubs | Usage/event collection |
| Azure Managed Redis | Cache used by enabled gateway features |
| Logic App Standard and storage | Usage ingestion and processing workflows |
| Log Analytics and Application Insights | Diagnostics, request telemetry and dashboards |
| Private endpoints | Private access to the configured services |

APIs, policies, Redis, API Center, workflow publication and other features are
controlled by environment inputs. Enabling an API surface does not automatically
create its external AI service, model or usable backend.

## Configuration

Only the dev environment is included, with its own inputs and remote-state configuration:

| Environment | Inputs | Backend |
|---|---|---|
| DEV | [terraform.tfvars](environments/dev/terraform.tfvars) | [backend.hcl](environments/dev/backend.hcl) |

Use these files for current names, SKUs, CIDRs, feature flags and tags.
Replace every `REPLACE_*` value in the dev inputs and backend, confirm IPAM/DNS,
approve APIM SKU/region/capacity, and populate Foundry
and embedding inputs before planning. Template sizing is not capacity approval,
zone-redundancy proof or a record of provisioned resources.

Workload, enterprise DNS and external Foundry subscription IDs and backend
account details are placeholders. Before applying, review the Terraform
plan and coordinate IPAM, hub routing/peering, firewall rules and DNS with the
network team; changing these inputs does not migrate existing resources.

### Prerequisites

- Approved subscription, names, non-overlapping address space, service capacity and tags.
- A bootstrapped state account/container and deployment-identity blob read/write/lease access.
- GitHub Environment `dev` and a matching protected `dev-apply` environment.
- OIDC federation and `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`,
  `AZURE_SUBSCRIPTION_ID` variables in each matching GitHub environment.
- `AZURE_STATE_RESOURCE_GROUP` and `AZURE_STATE_STORAGE_ACCOUNT` variables in `dev`, matching the configured backend.
- Deployment/RBAC permissions, enterprise private DNS access and any required Entra/Graph permissions.
- Runner connectivity to state, Key Vault and other private/data-plane dependencies.

State uses Entra authentication, blob leases and separate
`ai-gateway/<environment>.tfstate` keys. The backend subscription must match the
selected deployment subscription. Do not reuse Foundry's or another
environment's state.

## Connect to Foundry

Deploy Foundry first, then verify its actual resource ID, endpoint and model
deployments. Set the matching Gateway environment's:

- `external_foundry_subscription_id`
- `external_foundry_resource_ids`
- `external_foundry_endpoint`
- Approved model/backend and embedding settings required by enabled features.

Gateway creates the configured Foundry account role grants for its managed
identity. Foundry's current root outputs do not include its account ID/endpoint;
retrieve them from the deployed account through the portal or Azure CLI.

PII/content-safety features that require a Foundry endpoint must not be enabled
without that input. Set feature flags deliberately; validation rejects invalid
combinations rather than silently supplying working backends.

## Deploy and operate

Open [GitHub Actions](https://github.com/Swinerton/swinerton_ai_gateway/actions)
and select **02 - Swinerton AI Gateway Git Module - Terraform**.
Choose the branch, environment and operation:

| Operation | Behavior |
|---|---|
| `plan` | Validates/scans the configuration and shows proposed changes; does not deploy resources |
| `apply` | Generates a new plan, then applies that saved plan after any configured `*-apply` approval |
| `drift` | Read-only check of live resources against deployed Terraform state |

Normal plan/apply can adjust the runner's Key Vault allowlist when the approved
`kv_auto_detect_deployer_ip` bootstrap setting is enabled. This requires public
Key Vault access restricted by its firewall; it is not private-only access.
Arrange an approved private runner/access path when public bootstrap access is disabled.

Review all replacements and deletions. The pre-apply drift check blocks detected
drift and refresh errors for existing state. After a failed apply or workflow
publication timeout, inspect partial deployment and generate a fresh plan;
Terraform does not roll back successful changes.

### Drift checks

Manual drift checks support **DEV only**, with the selected environment's
credentials, subscription, backend and inputs. The weekday schedule checks
**DEV only**, at **07:43 UTC**.

Drift does not apply changes, write refreshed state or open firewalls. It needs
configured credentials, a valid backend and nonempty deployed state;
an unprovisioned environment cannot return a clean result.

- **CLEAN:** refresh completed with no detected drift.
- **DRIFT:** differences detected; review a normal plan before remediation.
- **ERROR:** access, placeholders, backend, empty state or refresh checks failed.

Set repository variable `TERRAFORM_READONLY_RUNNER` to an approved Linux runner
when private access is needed. The default `ubuntu-latest` runner may not have
that access. Sanitized, environment-labelled reports are retained for three days.

Drift reports include resource addresses, refresh actions and changed attribute
paths in the job log, Actions summary and artifact, with output changes listed
separately. Before/after values and raw plans are never published, and sensitive
subtrees are collapsed. Rerun older count-only checks to obtain these details.

## Networking and validation

- Existing enterprise private DNS zones are referenced; their forwarding/link
  path and routing are customer-owned. No automatic inter-VNet/hub connection is
  established by this root.
- APIM private ingress and outbound VNet integration are separate settings.
  Reaching private Foundry backends also requires suitable routing, DNS and
  HTTPS access from APIM, plus backend identity permissions.
- Logic App outbound integration does not make site/SCM ingress private.
  Private-only site deployment requires the optional endpoint, site/SCM DNS and
  verified client/runner access before disabling public ingress.
- Storage private endpoints do not disable public storage access. Review actual
  site, storage, vault and monitoring flags rather than assuming every service
  is private because the landing zone has private endpoints.
- `use_azure_monitor_private_link_scope=false` uses public monitoring paths;
  enabling private monitoring needs its complete service-specific DNS design.
- Gateway NSG rules are managed inline; out-of-band rule edits can be removed
  by a later apply. Cosmos capacity-mode and Event Hubs partition changes need
  a separately reviewed migration/replacement plan.
- Terraform success does not prove workflow publication, authenticated API/model
  calls, runtime-origin storage access, telemetry ingestion or alert delivery.
  Validate those paths after deployment from approved sources.

CI checks Terraform configuration, mocked regressions, provider coverage,
security and notebook dependency environments.
Run `bash scripts/ci/test-controls.sh` for offline control tests.
Keep the provider lock file with Linux/Windows checksums; notebook dependency
maintenance is documented in the
[validation README](modules/terraform-ai-gateway-landing-zone/validation/README.md).

## Outputs and reference

The root exports `resource_group_name`, `apim_gateway_url`, `apim_name`,
`key_vault_uri` and `vnet_id`. A gateway URL alone does not establish reachability.
See [outputs.tf](outputs.tf), [variables.tf](variables.tf) and the
[module README](modules/terraform-ai-gateway-landing-zone/README.md) for details.
