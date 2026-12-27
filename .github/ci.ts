import { $ } from "bun";

export const shared = [".github/ci.ts", ".github/workflows/validate-repository.yml", ".github/workflows/actions.lock"];

export const inputs = {
  lockfile: [".github/workflows"],
  resolve: [
    ".chezmoiscripts/run_onchange_after_reconcile-dev-tools.sh.tmpl",
    ".github/dev-tools",
    "dot_config/uv/uv.toml",
  ],
  hooks: [
    "dot_claude/scripts",
    "dot_config/gitleaks/agent-output.toml",
    "dot_local/bin/executable_scan-session-secrets",
    "dot_local/bin/scan-session-secrets.test.py",
    "dot_local/share/claude-launcher",
    "dot_zprofile",
    "dot_zshenv",
  ],
  smoke: [".chezmoiexternal.toml", "dot_zshrc"],
};

// The first parent of GitHub's test merge is the base. Include both paths of a rename.
if (import.meta.main) {
  const checks: string[] = [];
  if (process.env.GITHUB_EVENT_NAME === "pull_request") {
    for (const [job, paths] of Object.entries(inputs)) {
      const changed = await $`git diff --no-renames --name-only HEAD^1 HEAD -- ${shared} ${paths}`.text();
      if (changed) checks.push(job);
    }
  }
  console.log(`checks=${JSON.stringify(checks)}`);
}
