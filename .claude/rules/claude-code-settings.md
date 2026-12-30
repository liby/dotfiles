---
paths:
  - ".chezmoitemplates/claude/**/*"
  - ".chezmoiscripts/run_onchange_after_setup-claude-managed-settings.sh.tmpl"
  - "modify_private_dot_claude.json"
  - "dot_claude/modify_private_settings.json"
---

# Claude Code settings

Reasons for `settings.json` live here because `settings.test.ts` strips its template directives one line at a time and fails on a multi-line comment.

## Ownership

Seed only `model` so `/model` choices survive apply. Choosing Default deletes the key, and the next apply restores `opus`. Treat that as expected drift only while Default and `opus` are the same model.

Declare no effort setting: `/effort` saves per-model levels under `modelSettings`, which a managed subtree would erase on every apply; newer models ignore a top-level `effortLevel`; and `CLAUDE_CODE_EFFORT_LEVEL` overrides every session and makes `/effort` report that its change was not applied.

## Session behavior

- Leave `fallbackModel` unset with `CLAUDE_CODE_RETRY_WATCHDOG=1` so unattended sessions retry capacity errors on the requested model.
- Keep fullscreen rendering: resizing a shared session in classic mode leaves hard-wrapped copies in scrollback. Set it with `CLAUDE_CODE_NO_FLICKER=1`, because Claude Code silently ignores `tui` after two sessions are killed during startup. Leave `CLAUDE_CODE_DISABLE_MOUSE` unset for wheel and touch scrolling.
- `CLAUDE_CODE_SHELL` names Homebrew bash, not `/bin/bash`, because Claude Code refuses commands it judges too complex for bash 3. If the path stops being a working bash, it silently falls back to zsh. Without a shell snapshot it runs a login bash whose `path_helper` puts the system directories first; add a bash startup file only if that happens in practice.
- `CLAUDE_CODE_IMAGE_THUMBNAILS=1` is needed because Claude Code turns thumbnails on only in terminals it recognizes, and Rex is not one. [`CLAUDE.md`](../../dot_claude/CLAUDE.md.tmpl) tells the agent that its images are drawn; change the two together.
- Keep `CLAUDE_BASH_MAINTAIN_PROJECT_WORKING_DIR=1`: each Bash call then starts in the project directory, so a plain excluded `git` always acts on the session's checkout.
- The `WorktreeCreate` hook puts worktrees in `~/Code/worktrees` instead of inside the checkout. Work in a worktree entered with `EnterWorktree` can commit in the sandbox, while one made with `git worktree add` needs it off for every Git write. The hook also returns an existing worktree of the branch, because Claude Code asks a person, whatever the permission rules say, before `EnterWorktree` takes a `path` outside `.claude/worktrees`. It needs no `WorktreeRemove` hook: Claude Code keeps such a worktree unless the user or an explicit `discard_changes` says otherwise.

## Privacy and feature flags

`DISABLE_TELEMETRY=1` also stops the client that evaluates server-side feature flags, so a flag-gated feature stays at its default unless `modify_private_dot_claude.json` pins its flag. Check for such a gate before adding a setting. Do not fold the privacy variables into `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, which also disables automatic updates.

Only subscription sessions read the pinned flags, so gateway sessions never auto-dream. A dream can rewrite or delete files under `~/.claude/projects/*/memory/`. Leave `autoDreamEnabled` undeclared: `/memory` writes it to user settings, and an apply must not undo that choice.

Keep `syncClaudeAiSkills` and `syncClaudeAiPlugins` `false`: signed-in sessions sync the account's skills and plugins even with telemetry off.

`skipWebFetchPreflight=true` is a user decision. The preflight sends each WebFetch hostname to Anthropic's blocklist lookup, and [lookup failures can block fetches on otherwise working networks](https://github.com/anthropics/claude-code/issues/6388).

## Permission rules

An allow match skips the auto-mode classifier, except for documented cases such as protected paths and commands that carry per-command allowed domains. `sandbox.excludedCommands` decides only where a command runs, so an excluded command without an allow rule still goes to the classifier; do not mirror one list into the other.

- Declare a new credential path to the shared [agent guard](../../.github/CONCEPTS.md#agent-guard) first. Add a `Read` or `Edit` deny only for what the guard cannot reach, because Claude also applies those rules to every sandboxed process.
- Put a credential directory in `sandbox.filesystem.denyRead`, not a `Read(<dir>/**)` deny: after a `cd` into a target Claude cannot resolve, such a rule denies every relative read. Add no `Bash(*name*)` deny: it blocks commands that merely mention the name and misses a glob that matches it.
- Keep bare `Bash`, `PowerShell`, `Agent`, `Monitor`, and wildcarded interpreters, shells, or package-manager `run` commands out of `permissions.allow`: `auto` mode strips them before matching.
- `Bash(codex:*)` and `Bash(pi:*)` are allowed by user decision, because the classifier denies legitimate per-run flags as `Create Unsafe Agents`.
- Give another host CLI a global allow rule only when a reproducer on the current version shows Claude denying a command that its Skill grant matches.
- `additionalDirectories` holds `~/Code/.mbx/targets`, where mbx points each Cargo project's `target` symlink: Claude Code asks a person, even in auto mode, for a path that resolves through a symlink outside the working directories ([#97585](https://github.com/anthropics/claude-code/issues/97585)). Remove it once auto mode reviews such paths.

## Auto mode

The classifier reads `autoMode` only from user, managed, and `--settings` settings, never from a project `.claude/settings.json`.

- `autoMode.environment` carries machine-wide trust facts only. Its scope entry restates the rule in [`authority.md`](../../.chezmoitemplates/agents/authority.md); change the two together. Keep `$defaults` first and the `**Slot**: value` form.
- `autoMode` declares no `allow` entries, because `preallow@entwining-claude-marketplace` reads the user's words and allow entries cannot. Add one only for a denial preallow leaves to the classifier, after a replay with the global instructions shows the classifier denying without the entry and allowing with it.
- The `autoMode.soft_deny` entry is a user decision. The built-in `Merge Without Review` asks only whether a person approved the pull request, and preallow never sees what the classifier allows. The built-in `Git Push Destination` allow still covers the default branch, so the push hook keeps blocking direct pushes. Remove the entry if it adds asks for authorized landings without catching unauthorized ones.
- `autoModeEnvSetup.dismissed` in [`claude.json`](../../.chezmoitemplates/claude/claude.json) stops the setup prompt in sessions that do not load user settings, such as evaluation runs started with `--setting-sources project,local`. The declared `autoMode.environment` stops it everywhere else.

## Sandbox

- An `excludedCommands` entry exempts a call only when every segment is an excluded command with only its own arguments. A substitution, a heredoc, an inline assignment other than `TERM`, `LANG`, or `NODE_ENV`, a redirect other than `2>&1` in a call without a pipe, or one non-exempt segment keeps the whole call sandboxed. No entry can exempt Git's `-C`, `-c`, `--git-dir`, and `--work-tree`, options that name a file, such as `git config --file` and `git archive -o`, or `git clone`/`init`/`worktree add`/`worktree move`/`bundle create` with an absolute, `~`, or `..` path. Broaden a matcher only after an observed failure.
- `ps` and `pgrep` are excluded because a sandboxed process sees only processes in its own sandbox. Remove both once a sandboxed `ps -ax` lists outside processes.
- `surge-cli` is excluded because in the sandbox it answers `surge-cli couldn't connect to Surge on the local machine` even with its socket allowed.
- `allowWrite` adds `~/.claude` and `~/.codex` by user decision, for session stores and tools such as `gh skill update --agent codex`. Some files written there later run outside the sandbox. Sandboxed writes to the managed `~/.codex/config.toml` become possible too, so treat unexplained drift there as suspect.
- `allowRead` adds `~/.gnupg` because Claude Code's built-in credential list hides all of it, so sandboxed signature checks report `E` and signing fails. The more specific shared `denyRead` for `private-keys-v1.d` still wins. Keep `sandbox.credentials.preset` at its default: `none` would reopen every other store on the list, including later additions.
- `allowUnixSockets` adds `/private/tmp/claude-<uid>`, the sandbox's own `TMPDIR`, for mbx's cache socket; without it each Cargo build warns and falls back to FIFOs.
- Keep `network.strictAllowlist` unset: strict mode would also refuse the per-command domains that the classifier reviews.
- `allowLocalBinding=true` also lets sandboxed clients connect to `localhost`, so do not remove it as a server-only setting.
- `NODE_USE_ENV_PROXY=1` makes Node's `fetch` honor the sandbox proxy. Claude Code's own text says that the sandbox sets it, but on macOS it does not (2.1.358). Remove it only after a sandboxed Node CLI using `fetch` succeeds without it in a cleanly restarted session.

## Models and context

- The alias variables pin exact model IDs because the gateway serves only the IDs it has cleared, while Claude Code's built-in targets move with its upgrades. Both launcher modes read them, so move one when the gateway serves the new model, not when Claude Code does. Delegation call sites accept only bare aliases.
- Leave the auto-compact window unset: Claude Code picks about 400K for current 1M models, in gateway sessions too. Raise it with `/autocompact` if compaction visibly hurts long tasks.
- `promptCacheTtl: "1h"` is for gateway mode, which otherwise caches for 5 minutes; subscriptions already default to 1h. Keep `ENABLE_PROMPT_CACHING_1H` unset: it would also move subagents, workflows, and helper requests to 1h, whose short idle gaps rarely repay the write premium.

## Integrations

- Keep `CLAUDE_CODE_ENABLE_CFC=0` explicit: unset, the client falls back to `claudeInChromeDefaultEnabled` in `~/.claude.json`.
- `CLAUDE_CODE_DISABLE_CRON=1` removes `/loop` and the Cron tools, but `ScheduleWakeup` still registers, hence its deny. Remove the deny only after a fresh and a resumed session with the flag both expose no way to create, keep, or run a scheduled wakeup.
- `disableBundledSkills=true` keeps the repository-managed skill registry authoritative. Keep `disableWorkflows` unset because `ultracode` depends on dynamic workflows.
- `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` makes `owner/repo` plugin and marketplace sources clone over HTTPS without first trying SSH, which would open a YubiKey PIN prompt during background updates.
- `enabledPlugins` and `extraKnownMarketplaces` replace the live keys, so the Rexume plugin that `rexume install` registers must stay declared in both.
- Leave `pluginConfigs` undeclared so the user's `preallow@entwining-claude-marketplace` plugin keeps its per-machine model and effort.
- `disableAgentView: true` turns off background agents, which nobody uses here. Backgrounding a registered Rexume worker would continue it under a new session ID, so its task would stop collecting turns.
- Deny a built-in tool or agent only when it costs tokens in every request or conflicts with a mechanism here and the repository or another tool already does its job, as with Plan mode and the status line agent. That nobody used it is not enough. Shift+Tab still reaches Plan mode, because taking the key away would save no tokens.
- `crossSessionInbound: "accept"` is a user decision. Unset, Claude Code holds a message whose sender states a different permission-mode class, and one that states none, as Rexume's do, when the receiver bypasses permissions. A bypass worker would then wait for the user. The hold guards little here, because any session that can run Bash already reaches unsandboxed execution through the Rex socket; revisit it if that socket leaves `allowUnixSockets`.
