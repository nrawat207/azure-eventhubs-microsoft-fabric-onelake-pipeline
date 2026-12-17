---
applyTo: "**/*.cs,**/*.csproj"
---
- .NET 10, nullable enabled, warnings as errors, async with CancellationToken.
- `DefaultAzureCredential` (set the managed identity client ID in Azure). One long-lived producer client.
- Options pattern with validation on start. Structured logs; never log event payloads or account tokens.
- Money is an integer in minor units.
