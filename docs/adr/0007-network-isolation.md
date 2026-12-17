# ADR 0007: Network isolation

- **Status:** Accepted (private networking is optional and off by default)
- **Date:** 2026-12-17

## Context

Regulated customers often require private connectivity. The spec adds a parameter `enablePrivateNetworking` that deploys a VNet, private endpoints and private DNS. Fabric Eventstream reaching a private Event Hubs needs a streaming virtual network data gateway, which is a manual step. The default must work for a reference deployment without a VNet.

## Options

1. **Public endpoints with Entra auth, local auth disabled.** Simple and cheap. Trade-offs: the hub has a public endpoint, protected only by identity and TLS 1.2+.
2. **Private endpoints for Event Hubs and the Container Apps environment in a VNet.** Trade-offs: more resources, private DNS to manage, and the Eventstream needs a VNet data gateway.
3. **Public endpoints with IP firewall rules.** Trade-offs: a rule list to maintain, and it does not stop access from allowed networks.

## Decision

- Default (`enablePrivateNetworking = false`): option 1. TLS 1.2 minimum and `disableLocalAuth: true` are always on.
- When `enablePrivateNetworking = true`: option 2 via `infra/modules/network.bicep`. The Container Apps subnet has a minimum of /27. The owner must create the streaming virtual network data gateway for Eventstream; this is documented in the setup guide and is **not automated**.

## Consequences

- Positive: a clear switch for isolation; the default is reproducible.
- Negative: the private path is not tested in this repository (**NOT RUN**), so it is a design, not a verified deployment.
- Negative: Fabric-side private connectivity relies on a gateway that the scripts do not create.

## Revisit when

- The private path is load tested or deployed in a real environment.
- Fabric adds automated VNet gateway support to the Fabric REST API.
