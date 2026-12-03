# Swinerton AI Foundry Landing Zone

Terraform configuration for the Swinerton AI Foundry platform: private AI
services, projects, data dependencies and networking. The separate
[AI Gateway repository](https://github.com/Swinerton/swinerton_ai_gateway)
provides API Management and gateway policies.

This root uses the checked-in
[AI Landing Zone module](modules/terraform-azurerm-avm-ptn-aiml-landing-zone/README.md).
The module supports a broader architecture; this repository enables only the
Foundry components configured in its environment files.

## What it deploys

| Component | Purpose |
|---|---|
| Resource group and VNet | Dedicated landing-zone resources and address space |
| Agent and private-endpoint subnets | Agent network injection and private service connectivity |
| Foundry account and projects | AI project and agent platform |
| Model deployments | Created only for entries in `model_deployments` |
| AI Search | Search and retrieval for AI workloads |
| Cosmos DB | Application and agent data |
| Key Vault | Secrets and key management |
| Storage | Artifacts and files |
| Private endpoints and NSG | Private service access and subnet traffic controls |
| Log Analytics and diagnostics | Monitoring destinations and configured diagnostic settings |

Search, Cosmos DB, Key Vault and Storage have individual `enable_*` flags.
Optional workload/P3 subnets, a validation VM, extra diagnostics and platform
alerts are controlled separately. Configuring a feature does not prove it has
been deployed or validated.

APIM, enterprise firewall/hub connections, Bastion and application hosting are
not enabled by this root. Review the plan for module-derived resources: the
pinned module creates a firewall public IP when its local firewall is enabled or
`retain_firewall_public_ip` is explicitly enabled to preserve an existing IP.

## Configuration

Only the dev environment is included, with its own inputs and remote-state configuration:

| Environment | Inputs | Backend |
|---|---|---|
| DEV | [terraform.tfvars](environments/dev/terraform.tfvars) | [backend.hcl](environments/dev/backend.hcl) |

Use these files for current resource names, SKUs, CIDRs, feature flags and tags.
Do not treat template values as approved customer inputs or as live inventory.
Replace every `REPLACE_*` value in the dev inputs and backend before planning.
Workload and enterprise DNS subscription IDs and backend account details are placeholders.
Before applying, review the Terraform
plan and coordinate IPAM, hub routing/peering, firewall rules and DNS with the
network team; changing these inputs does not migrate existing resources.
Empty `model_deployments`
means no model is deployed, regardless of whether the Foundry account exists.

### Prerequisites

- Approved subscription, names, non-overlapping IPAM allocation, tags and service/model capacity.
- A bootstrapped state account/container and deployment-identity blob read/write/lease access.
- GitHub Environment `dev` and a matching protected `dev-apply` environment.
- OIDC federation and `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`,
  `AZURE_SUBSCRIPTION_ID` variables in each matching GitHub environment.
- `AZURE_STATE_RESOURCE_GROUP` and `AZURE_STATE_STORAGE_ACCOUNT` variables in `dev`, matching the configured backend.
- Required deployment/RBAC permissions, existing private DNS zones and customer-managed DNS resolution/routing.
- Runner access to state storage and any required private/data-plane endpoints.

State uses Entra authentication and separate `ai-foundry/<environment>.tfstate`
keys. The backend subscription must match the selected environment's deployment
subscription. Do not reuse another environment's state or bypass blob leases.

## Deploy and operate

Open [GitHub Actions](https://github.com/Swinerton/swinerton_ai_foundry/actions)
and select **01 - Swinerton AI Foundry Landing Zone - Terraform**.
Choose the branch, environment and operation:

| Operation | Behavior |
|---|---|
| `plan` | Validates/scans the configuration and publishes proposed changes; does not apply |
| `apply` | Generates a new plan, then applies that saved plan after any configured `*-apply` approval |
| `drift` | Read-only check of live resources against deployed Terraform state |

Review additions, replacements and deletions before approving an apply.
After a failed apply, inspect partial changes and generate a fresh plan;
Terraform does not automatically roll back successful changes.

### Drift checks

Manual drift checks support **DEV only**, using its GitHub
environment, subscription, backend and inputs. The existing weekday schedule
checks **DEV only**, at **07:23 UTC**.

Drift does not provision resources, write refreshed state, open firewalls or
remediate differences. It requires a configured environment and nonempty deployed
state; an unprovisioned environment is **not** a clean result.

- **CLEAN:** refresh completed with no detected drift.
- **DRIFT:** differences detected; review a normal plan before changing anything.
- **ERROR:** credentials, placeholders, backend, state, network or refresh checks failed.

Configure repository variable `TERRAFORM_READONLY_RUNNER` for an approved Linux
runner when private connectivity is required. The default is `ubuntu-latest`,
which does not guarantee access to private services. Reports are sanitized,
environment-labelled and retained for three days.

When drift is found, the job log, Actions summary and report list Terraform
resource addresses, refresh actions and changed attribute paths. Output changes
are listed separately. Before/after values and raw plans are never published;
sensitive subtrees are collapsed. Older count-only runs must be rerun to obtain
these details.

## Networking and validation

- Key Vault creation honors `key_vault_sku` instead of inheriting the resource
  module's Premium default. All current environment inputs request Standard.
  Existing dev vaults were observed as Premium; review their next plans for
  SKU updates and confirm that no HSM-backed keys require Premium before apply.
- DEV sets `retain_firewall_public_ip = true` to preserve its existing
  firewall public IP and associated Terraform telemetry resources without
  enabling a firewall.
- DEV sets `log_analytics_public_network_access_enabled = true` to keep
  public ingestion and queries enabled.
  These settings do not enable anonymous access or change workspace permissions.
- Existing enterprise private DNS zones are referenced; this root does not
  create duplicate zones or manage their existing VNet links.
- DNS servers, forwarding, routes and approved network flows must work from
  the actual client, agent and deployment-runner origins.
- DEV retains the legacy SQL rule key `devvms_sql_storage_in` and Azure
  name `Allow-DevVMs-SQL-Storage-In`. Renaming them can cause a priority-220
  `SecurityRuleConflict`; review identity changes separately.
- Workload/P3 subnets require their own approved NSGs and network dependencies.
  Their creation does not deploy the workloads that consume them.
- Do not force diagnostic destination types or overwrite separately managed
  NSG rules merely to suppress refresh-only notices in a plan.
- Terraform/CI success is not DNS, TLS, authenticated inference, telemetry or
  alert-delivery acceptance. Retain tests from approved sources after deployment.

CI checks Terraform configuration, offline regressions and security controls.
Run `bash scripts/ci/test-controls.sh` for isolated drift/dependency-control tests.
Keep the provider lock file; approved provider updates must retain Linux and
Windows checksums.
Run `pwsh -File scripts/Test-DeploymentWiring.ps1` for mocked SKU passthrough
and firewall public-IP retention and Log Analytics access regressions; no Azure
resources are deployed.

## Handoff to AI Gateway

After Foundry deployment, provide the matching environment's Foundry
subscription ID, account resource ID, service endpoint and approved model details
to Gateway. Private connectivity and model capacity are separate prerequisites.

The root currently exports `virtual_network`, `subnets` and
`log_analytics_workspace_id`; it does **not** export the Foundry account ID or
endpoint. Retrieve those from the deployed account through the portal or Azure
CLI. See [outputs.tf](outputs.tf) for the actual output contract.

For module capabilities and input details, see the
[module README](modules/terraform-azurerm-avm-ptn-aiml-landing-zone/README.md)
and this root's [variables.tf](variables.tf).
