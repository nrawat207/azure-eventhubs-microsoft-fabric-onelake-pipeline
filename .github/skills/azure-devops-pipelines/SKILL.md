---
name: azure-devops-pipelines
description: Author the multi-stage Azure DevOps YAML deployment. Use for .azuredevops/ and azure.yaml.
---
Stages: Validate (bicep lint, dotnet test, py_compile) → Infra (what-if, deploy, publish outputs) → Image (ACR build) → Fabric (deploy script, roles) → Smoke (short producer run, reconcile).
Variables per environment in variable groups; document every name in the setup guide with no values.
Pass Bicep outputs to later stages with output variables.
