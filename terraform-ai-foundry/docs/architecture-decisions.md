# Architecture Decisions

## Subscription boundary

AI Foundry and AI Gateway use separate subscriptions and separate Terraform states. Both subscriptions belong under the existing AI Dev Test Landing Zone management group. Management-group placement and role assignments are customer-owned prerequisites.

## Network ownership

Terraform creates each greenfield spoke VNet and its subnets. The customer networking team creates the virtual hub connections to the existing enterprise VWAN and applies central routing/security controls. The landing-zone Terraform does not create either connection.

Both VNets are spokes of the production hub `WU-SDWAN-VWAN-VH1`. The hub is a secured hub with an Azure Firewall (policy `FW-POL-WESTUS-PROD-VH1`) and no routing intent. Each AI hub connection:

- is associated with the custom hub route table `RT-AI` (`0.0.0.0/0` to the hub firewall),
- propagates to no route tables,
- has internet security enabled.

The hub `defaultRouteTable` has a static route for `10.63.0.0/18` and `10.63.64.0/18` to the hub firewall. All traffic into and out of the AI VNets, including Foundry-to-Gateway traffic, passes through the firewall. The VNets need no UDRs.

No direct Foundry-to-Gateway VNet peering is created. Peering would carry Foundry-to-Gateway traffic around the hub firewall, so do not add it. Spoke-to-spoke traffic is allowed by firewall rule `AI-Intra-443` (TCP 443 both ways). The subnet NSGs add a second layer: `Allow-AI-Intra-In` and `Allow-AI-Intra-Out` allow both AI ranges (see `nsg_security_rules` in `environments/dev/terraform.tfvars`).

The hub firewall must keep its default SNAT setting, which does not translate private (RFC 1918) addresses. The NSGs match on the original source addresses. With SNAT for private ranges turned on, traffic would arrive from the firewall's address and `Deny-NonAI-Private-In` would drop it.

The hub connections are a deployment gate for Gateway integration. Before it is enabled, the customer networking team provides:

- the virtual hub resource ID,
- both hub-connection IDs,
- the route-table association and propagation details,
- effective-route evidence showing both spoke prefixes next-hop to the hub firewall.

## Addressing

Dev AI Foundry uses `10.63.64.0/18`; Dev AI Gateway uses `10.63.0.0/18`. Allocated subnets do not consume the full ranges. Production follows the same topology but requires separate IPAM-approved CIDRs.

## Private connectivity and DNS

PaaS services use private endpoints and public access is disabled where supported. Private DNS zone ownership and enterprise resolver IPs must be confirmed before deployment. If zones are centrally owned, adapt the AVM inputs to consume the approved zone resource IDs rather than creating duplicates.

Network reachability and DNS are separate requirements. The Gateway VNet must resolve the Foundry inference hostname to the Foundry private-endpoint IP through central resolver/forwarding or an approved private DNS zone link. A hub connection by itself does not provide private DNS resolution.

## Deployment order

1. Approve architecture, naming, IPAM, DNS, RBAC, and regional capacity.
2. Deploy Foundry and capture account IDs/private endpoints/VNet output.
3. Configure Gateway external Foundry inputs and deploy Gateway.
4. Customer connects both VNets to the VH1 hub (associated with `RT-AI`, propagating to none) and validates effective routes, firewall logs, and DNS.
5. Run end-to-end private resolution, identity, APIM policy, telemetry, and agent tests.
