---
applyTo: ".azuredevops/**/*.yml"
---
- Azure DevOps service connection with workload identity federation; no client secrets.
- Stages use templates. PRs run validation only. uat and prod use Environments with approvals.
- Run `what-if` before every infrastructure deployment. Pin task major versions and tool versions.
