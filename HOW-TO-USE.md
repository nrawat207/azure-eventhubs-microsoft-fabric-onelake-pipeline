# How to run this pack
1. Unzip into an empty folder, `git init`, and commit.
2. Open it in VS Code with GitHub Copilot signed in. Trust the workspace.
3. Open Copilot Chat in agent mode and run `/build-blueprint`. Pick a strong reasoning model.
4. Approve terminal commands as asked. Do not auto-approve cloud commands.
5. If it stops (turn or usage limits), run `/continue-blueprint`. Repeat until PROGRESS.md has no TODO.
6. Run `/verify-blueprint` and fix findings.
7. When ready to spend money, run `/deploy-dev`.
8. Before publishing: replace `<your-username>` and the profile links in README.md.

If prompts do not appear, update VS Code and the Copilot extension. Copilot can skip or get things wrong, so review the diff, especially role assignments and Fabric API payloads.

Deploy to Azure button: not included. It needs a publicly hosted ARM template and would deploy only the Azure resources, not the Fabric items. Ask Copilot to add it once the repo is public.
