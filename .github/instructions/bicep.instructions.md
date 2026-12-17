---
applyTo: "**/*.bicep,**/*.bicepparam"
---
- Scope one module per resource family. Every parameter has `@description`; constrain with `@allowed`/`@minValue`.
- Names from `uniqueString(resourceGroup().id)` plus env; tags: env, owner, costCenter, dataClassification.
- Never output secrets or call `listKeys()`. Role assignment names use `guid()`.
- Production settings live in `.bicepparam`, not in `if` chains.
