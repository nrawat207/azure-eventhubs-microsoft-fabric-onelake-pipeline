# Repository instructions
You are building a client-ready BFSI reference architecture: Azure Event Hubs → Microsoft Fabric Eventstream → Eventhouse and Lakehouse (OneLake).

## Sources of truth (highest first)
1. `.blueprint/SPEC.md`: what to build. Do not change scope.
2. `.blueprint/BACKLOG.md`: order of work and acceptance checks.
3. `.blueprint/PROGRESS.md`: current state. Update it after every task.
4. Skills in `.github/skills/` and rules in `.github/instructions/`.

## Work loop
Repeat until every backlog task is DONE or BLOCKED:
1. Pick the first TODO task whose dependencies are DONE.
2. Read the matching skill.
3. Write complete files. No `TODO`, `...`, stubs or "implement here".
4. Run the task's check. Fix and rerun until it passes.
5. Update PROGRESS.md (status, files, check command, result).
6. Commit with a Conventional Commit message if git is available.
7. Start the next task without asking for permission.

## Stop only when
- an action would create, change or delete real cloud resources, or cost money;
- a secret, tenant ID, subscription ID or other value only the owner has is required to continue;
- the same check has failed 3 times with different fixes (mark BLOCKED, record why, continue with independent tasks).
Missing values are not a reason to stop: use a parameter or a clearly named placeholder.

## Non-negotiables
- No secrets, keys or connection strings in code, parameters, logs or pipelines. Entra ID only.
- Synthetic data only. Never real customer, card (PAN) or bank data.
- Verify Azure/Fabric API versions, payloads and preview status against current Microsoft Learn documentation before using them. If you cannot browse, say so in PROGRESS.md under "Unverified".
- Never report a check as passed unless you ran it. Use NOT RUN with the reason.
- Never invent performance, latency or cost results.
