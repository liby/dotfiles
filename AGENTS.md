Dotfiles managed by [chezmoi](https://www.chezmoi.io/) from `~/.local/share/chezmoi` to `$HOME`. Standard source prefixes and template mechanics live in the [chezmoi reference](https://www.chezmoi.io/reference/); this file records only repository-specific workflows and traps.

This repository targets Apple Silicon macOS only. Use the `/opt/homebrew` prefix directly; do not add Intel `/usr/local` branches until a supported machine requires them.

This repository is public. Unless the user says otherwise, its tracked paths, file contents, and commit messages must not name the user's employer or tie a host, internal product, project, or person to it, and a mention already in its history is not permission. Employer-specific values come from chezmoi data prompted for in `.chezmoi.toml.tmpl`, from Maskey entries that scripts read when they run, or from encrypted files; keep the prompts, defaults, and examples for them generic.

## Workflow

- After editing `.chezmoi.toml.tmpl`, run `chezmoi init` to regenerate `~/.config/chezmoi/chezmoi.toml`; never edit that generated file directly.
- On a fresh `chezmoi init`, `R` status is expected for every script; the `run_after_` scripts without `once_` or `onchange_` show `R` on every run.
- Claude Code loads this file natively only while the repository has no `CLAUDE.md`, `.claude/CLAUDE.md`, or `CLAUDE.local.md`, so do not add one; put Claude-only project rules in `.claude/rules/`, which loads beside this file.
- Before committing, run `chezmoi status --exclude=encrypted <dest-path>` and `chezmoi diff --recursive --exclude=encrypted <dest-path>` for each changed non-secret managed target in scope (unlike `status`, `diff` does not recurse by default and prints nothing for a directory target); never run bare `chezmoi status` or `chezmoi diff`, which can generate decrypted target content. Reserve repository-wide status checks for requested drift audits, and report inaccessible targets as gaps in those audits without widening permissions. Read `-` as destination-only and `+` as rendered-target-only. Re-add destination-only drift only when it belongs to the requested change; report unrelated drift without modifying it. When both destination and target changed, show the scoped diff.
- Use `chezmoi merge <dest-path>` only for an explicitly selected non-encrypted, non-`modify_` target; a templated target requires manual review to preserve template directives.
- When retiring or replacing a managed path, verify the exact non-secret destination, then delete the obsolete source and the existing live destination in the same change. Never add `remove_` entries, compatibility readers, or other migration markers; handle any later residue through an explicit audit. In retirement commits, name the affected non-secret target paths or fields, explain why they were removed, and note any local content to preserve.
- Keep each managed skill to its own capability and usable when installed alone with its bundled files and required tools. When it needs a result that another capability produces, state the result it needs and the constraints this skill places on that result, not how to obtain it. Test each such line by substituting an equivalent provider: if the skill text would have to change, the line carries another capability's mechanism, such as a sibling skill's name, its tool or files, or its procedure.
- Put each skill's capability, realistic user intents and adjacent-task boundaries in its description. Do not add invocation pointers elsewhere merely to compensate for a weak description; explicit user invocations and genuine workflow requirements remain valid.
- For agent skill changes, run the commands of the [`validate-repository`](.github/workflows/validate-repository.yml) workflow, which checks the skills, local links across the repository, and the routing and credential consumer contracts.
- Preserve order where it affects behavior, including workflow steps and hook lists. When choosing a layout for unordered configuration keys, prefer an established upstream order from the schema, examples, or generated output; otherwise use alphabetical order for small or unrelated sets and functional groups when they aid navigation. Do not reorder an existing file merely to match another one.
- In Markdown source, never hard-wrap prose to a fixed column. Keep each prose paragraph, including the prose portion of a list item or blockquote, on one physical line; when content needs intentional separation, create an explicit Markdown block instead of a soft line break. Preserve separate lines for headings, blank paragraph boundaries, separate list items, table rows, fenced code, and explicit hard breaks ending in two spaces or a backslash.
- When fixing policy from reported incidents, derive the discriminating test first and keep incident nouns out of policy surfaces.

## Encrypted Files

Treat ciphertext as opaque under [Protected Inputs](.chezmoitemplates/agents/protected-inputs.md): inspect metadata only, and hand operations that expose or derive plaintext to the user, including decrypt, `chezmoi edit`, `chezmoi re-add`, and `chezmoi merge`. Adding or re-encrypting a real secret also belongs to the user; add a non-secret file encrypted with `chezmoi add --encrypt <file>`. Never run `chezmoi merge` for an encrypted target or edit an `encrypted_*.asc` source directly.

A ciphertext source may share a commit with related non-secret changes. Describe it generically, such as `update encrypted allowed_signers`, using metadata and the user's change classification without inferring plaintext changes.

## Maintenance map

Keep prose only when a realistic reader needs it to edit, operate, adopt, or understand this setup and cannot reliably get it elsewhere. Place it at the first decision it must change:

| Surface | Where | Owns |
| --- | --- | --- |
| Agent entrypoint | This file | Actions needed before choosing or reading a narrower owner |
| Visitor entry | [`.github/README.md`](.github/README.md) and its Chinese version | What the setup offers and why it is worth borrowing, for readers arriving from a link with no task yet: short sentences, each piece linked to its owner |
| Setup and adoption | [`.github/SETUP.md`](.github/SETUP.md) | Adapting, installing, operating, and updating the setup |
| Cross-file contract | [`.github/CONCEPTS.md`](.github/CONCEPTS.md) | Design, lifecycle, and operator rationale that spans sources |
| Path or capability instruction | The narrowest path rule or skill | Instructions needed only when that path or capability is active |
| Exact edit rationale | A comment at that line or block | A non-obvious reason or invalidation condition |
| Deterministic requirement | A schema, test, or hook | Enforcement that should not depend on Agent recall |

Keep one owner per action. Retain overlap only when each surface constrains a different decision, boundary, or audience, and link rather than restate supporting detail.

## Before inspecting, changing, or running a matching surface

Read its narrowest owner, then read the owner for the behavior under test.

| Area | Trigger | Read |
| --- | --- | --- |
| Repository validation | `.github/workflows/**`, `.github/tests/**` | [Repository validation](.github/CONCEPTS.md#repository-validation) |
| Bootstrap and packages | `Brewfile`, `.chezmoiexternal.toml`, `.chezmoiscripts/**`, `.chezmoitemplates/input-source-pro/**`, `.github/dev-tools/**`, `.github/renovate.json`, `dot_bunfig.toml`, `dot_cargo/config.toml`, `dot_config/uv/uv.toml`, `dot_homebrew/brew.env`, `dot_local/bin/executable_rust-analyzer`, `dot_proto/dot_prototools`, `private_Library/private_Preferences/pnpm/**`, `private_Library/Rime/**`, the unattended-upgrades LaunchAgent and helper under `private_Library/` | [Bootstrap](.github/CONCEPTS.md#bootstrap), [Package and tool ownership](.github/CONCEPTS.md#package-and-tool-ownership); for a script that writes preferences, also [Configuration ownership](.github/CONCEPTS.md#configuration-ownership) |
| Shell startup | `dot_zshenv`, `dot_zprofile`, `dot_zshrc` | [Shell startup](.github/CONCEPTS.md#shell-startup) |
| Git signing | `dot_config/git/config.tmpl`, `dot_config/git/executable_git-ssh-gpg-agent`, `.chezmoitemplates/git/**`, `private_dot_ssh/private_config`, `.chezmoiscripts/run_onchange_after_setup-gitconfig.sh.tmpl` | [Git identity and signing](.github/CONCEPTS.md#git-identity-and-signing) |
| GitLab CLI | `.chezmoiscripts/run_onchange_after_setup-glab.sh.tmpl`, `.chezmoitemplates/glab/**`, `dot_config/private_glab-cli/**`, glab's live configuration | [GitLab CLI configuration](.github/CONCEPTS.md#gitlab-cli-configuration). Treat the deployed `config.yml` as credential-bearing: inspect the modifier and its template, and do not read, diff, or re-add the destination |
| Codex | `.chezmoitemplates/codex/**`, `.chezmoitemplates/sandbox/**`, `dot_codex/**`, `.chezmoiscripts/run_onchange_after_setup-codex-requirements.sh.tmpl`, `~/.codex/config.toml`, `/etc/codex/requirements.toml`, the bundled Browser cache | [Codex configuration](.github/CONCEPTS.md#codex-configuration) |
| Claude Code | `.chezmoitemplates/claude/**`, `.chezmoitemplates/sandbox/**`, `modify_private_dot_claude.json`, `dot_claude/**`, `.chezmoiscripts/run_onchange_after_setup-claude-managed-settings.sh.tmpl`, `~/.claude/settings.json`, `/Library/Application Support/ClaudeCode/managed-settings.json` | [`.claude/rules/claude-code-settings.md`](.claude/rules/claude-code-settings.md); for changes shared with Codex, also [Shared agent instructions](.github/CONCEPTS.md#shared-agent-instructions) |
| Shared agent instructions | `.chezmoitemplates/agents/**`, `dot_claude/CLAUDE.md.tmpl`, `dot_codex/AGENTS.md.tmpl`, `private_dot_pi/private_agent/private_AGENTS.md.tmpl` | [Shared agent instructions](.github/CONCEPTS.md#shared-agent-instructions), then the runtime-specific owner for every root template in scope |
| Pi | `.chezmoitemplates/pi/**`, `private_dot_pi/**`, `.chezmoiscripts/run_onchange_after_install-pi-extensions.sh`, `~/.pi/agent/**` | [Pi configuration](.github/CONCEPTS.md#pi-configuration) |
| Oracle | `.chezmoitemplates/oracle/**`, `private_dot_oracle/**`, `~/.oracle/config.json` | [Oracle configuration](.github/CONCEPTS.md#oracle-configuration) |
| Rex integration | `dot_config/rex/**`, `dot_local/bin/executable_setup-rex`, `dot_local/bin/executable_open`, `.chezmoiscripts/run_onchange_after_setup-rex.sh`, `.chezmoiscripts/run_onchange_after_reload-rex-config.sh.tmpl`, `.chezmoiscripts/run_after_check-skill-versions.sh.tmpl`, `dot_codex/hooks.json`, the Rex `SessionStart` entry in `.chezmoitemplates/claude/settings.json` | [Rex integration](.github/CONCEPTS.md#rex-integration); for the preference scripts and `setup-rex`, also [Configuration ownership](.github/CONCEPTS.md#configuration-ownership) |
| Agent guard | `dot_codex/managed-hooks/executable_guard-bash`, `dot_ignore`, `dot_config/agent-guard/**`, `.chezmoitemplates/sandbox/credential-directories.json`, the guard entries in `Brewfile`, `.chezmoitemplates/claude/settings.json`, and `.chezmoitemplates/codex/requirements.toml` | [Agent guard](.github/CONCEPTS.md#agent-guard) |
| Agent browser | `dot_local/bin/executable_chrome-agent`, `.chezmoitemplates/mcp/servers.json`, `private_dot_pi/private_agent/modify_private_mcp.json`, `browser.remoteChrome` in `.chezmoitemplates/oracle/config.json`, the `google-chrome@beta` entry in `Brewfile` | [Agent browser](.github/CONCEPTS.md#agent-browser) |
| Managed skills | `dot_agents/skills/**`, `~/.agents/skills/**` | `write-skill` and [Managed skill registry](.github/CONCEPTS.md#managed-skill-registry) |
| Snowflake CLI | `dot_local/bin/executable_snow`, `dot_agents/skills/ops/references/snowflake.md` | [Snowflake CLI execution](.github/CONCEPTS.md#snowflake-cli-execution) |
| Credentials | `.chezmoi.toml.tmpl`, any source that invokes `mk` | [Identity and encrypted data](.github/CONCEPTS.md#identity-and-encrypted-data) and the [Credential-backed features](.github/CONCEPTS.md#credential-backed-features) consumer contract |
