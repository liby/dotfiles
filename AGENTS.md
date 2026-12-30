[chezmoi](https://www.chezmoi.io/) manages `$HOME` from `~/.local/share/chezmoi`. Follow its [reference](https://www.chezmoi.io/reference/) for source prefixes and templates.

Target Apple Silicon macOS only. Use `/opt/homebrew` directly.

This repository is public. Unless the user says otherwise, its tracked paths, file contents, and commit messages must not name the user's employer or tie a host, internal product, project, or person to it, and a mention already in its history is not permission. Employer-specific values come from chezmoi data prompted for in `.chezmoi.toml.tmpl`, from Maskey entries that scripts read when they run, or from encrypted files; keep the prompts, defaults, and examples for them generic.

## Workflow

- Push only on request, even to task branches. For local work, omit push status and offers to push.
- Before each push, regroup the pull request's commits so that the list tells the user what they asked for and got. What one request set in motion stays in one commit through its reviews, follow-ups and incidental fixes. When a broad review changes unrelated things, sort them into a few areas, such as the Mac and the agents, and put leftover small changes, such as a CI or link fix, with the closest one. Only a decision the user made in its own right, such as replacing the shell, gets its own commit. Agents later search the history for why something is the way it is, so explain each change and its reason in the body. Changes are undone by a new edit, not `git revert`, so being revertible alone is no reason to split.
- Before adding init questions, scripts or overrides, weigh their upkeep against what the app and existing configuration leave unsolved on the intended Macs.
- Before dropping a [redundant setting](.github/CONCEPTS.md#configuration-ownership), check what survives apply and what the app reads and writes back without the key.
- Edit `.chezmoi.toml.tmpl` and run `chezmoi init` to regenerate `~/.config/chezmoi/chezmoi.toml`.
- Put Claude-only project rules in `.claude/rules/`.
- Before committing, run `chezmoi status --exclude=encrypted <dest-path>` and `chezmoi diff --recursive --exclude=encrypted <dest-path>` for each changed non-secret managed target. Never run bare status or diff because either can expose plaintext. Reserve repository-wide status for requested drift audits. Report inaccessible targets without widening permissions. Omit routine encrypted exclusions from drift reports.
- In the diff, `-` is destination-only and `+` is rendered-target-only. Show the scoped diff when both sides changed. Re-add only in-scope drift and report unrelated drift without changing it.
- Use `chezmoi merge` only on an explicitly selected, non-encrypted, non-`modify_` target. Review template directives manually.
- When replacing or retiring a mechanism, remove in-scope scripts, settings, tests and instructions that only it needed. For each removed or replaced managed path, verify the exact non-secret destination and remove obsolete source and live files together. Audit later residue explicitly. Keep compatibility readers and migration markers out of source. In the commit, name the non-secret paths or fields, the reason and any local content to preserve.
- Verify configuration changes on normal launch or update. A clean `chezmoi diff` or an injected test value cannot establish that the app picked up the change. Report any unverified effect.
- Preserve order wherever it affects behavior, including workflow steps and hooks. For unordered settings, follow upstream order where available, otherwise alphabetize small or unrelated sets and group related keys by function. Keep existing order when only another file’s style differs.
- In Markdown templates, keep each prose paragraph on one physical line except at explicit hard breaks.

## Encrypted Files

Keep repository ciphertext, including `encrypted_*.asc`, opaque under [Protected Inputs](.chezmoitemplates/agents/protected-inputs.md). Never edit ciphertext directly. Leave `chezmoi edit`, `re-add`, and `merge` on encrypted targets and adding or re-encrypting real secrets to the user. Use `chezmoi add --encrypt <file>` for a non-secret file.

## Maintenance map

In both languages, the [README](.github/README.md) tells newcomers in short sentences what is worth borrowing and links to the details. [SETUP](.github/SETUP.md) covers adapting, installing, operating, and updating the setup. [CONCEPTS](.github/CONCEPTS.md) holds what an agent with the relevant files open would still get wrong and no single file can say: constraints that span files, user decisions, accepted risks, and failures that stay silent.

Why a change was made goes in its commit message. Write it in a doc or comment only when a later edit would go wrong without it, in one or two lines beside the code when one file is affected and in CONCEPTS otherwise. Rewrite the passage it belongs to instead of appending another.

Give each action one owner. Repeat guidance only when it serves a different decision, boundary, or audience, and link to the owner for supporting detail. In a documentation audit, check even unchanged claims about other tools against their current code or docs and include those claims in the review. When an incident prompts a policy change, define the distinguishing test first and keep incident-specific names out of the rule.

## Before inspecting, changing, or running a matching surface

Read the narrowest relevant section first. For packages, setup scripts, and unattended upgrades, read [Bootstrap](.github/CONCEPTS.md#bootstrap) and [Package and tool ownership](.github/CONCEPTS.md#package-and-tool-ownership). For zsh startup, read [Shell startup](.github/CONCEPTS.md#shell-startup). For runtime settings, read the relevant [Codex](.github/CONCEPTS.md#codex-configuration), [Claude Code](.claude/rules/claude-code-settings.md), [Pi](.github/CONCEPTS.md#pi-configuration), or [Antigravity CLI](.github/CONCEPTS.md#antigravity-cli-configuration) guidance. Before testing `private_Library/Rime`, read Package and tool ownership.

- For shared instruction fragments and root templates, read [Shared agent instructions](.github/CONCEPTS.md#shared-agent-instructions) and each affected runtime’s guidance. Share decision rules across Claude Code, Codex, Pi, and Antigravity CLI. Adapt only their delivery or enforcement to runtime capabilities. Before retiring a workaround, verify what prevents the original failure without it in each affected runtime.
- The header comments of the lists in `.chezmoitemplates/sandbox/` say what may be added. Check a change against every runtime that renders the list, because some of their templates add to it or leave entries out.
- For workflows and tests, read [Repository validation](.github/CONCEPTS.md#repository-validation) and the section for the behavior under test. For managed skills, use write-skill and the [Managed skill registry](.github/CONCEPTS.md#managed-skill-registry). After a skill edit, run the [repository validation commands](.github/workflows/validate-repository.yml). The Snowflake wrapper `dot_local/bin/executable_snow` and its skill reference also need [Snowflake CLI execution](.github/CONCEPTS.md#snowflake-cli-execution).
- For Rex setup, preferences, and session hooks, including `dot_local/bin/executable_open` and `.chezmoitemplates/agents/merge-rex-hooks.tmpl`, read [Rex integration](.github/CONCEPTS.md#rex-integration). Before changing setup-rex or any script that writes preferences, also read [Configuration ownership](.github/CONCEPTS.md#configuration-ownership).
- For the env file sentence in `.chezmoitemplates/agents/protected-inputs.md`, read [Environment file edits](.github/CONCEPTS.md#environment-file-edits).
- Follow the entry inside a shared file. Guard hooks, `dot_ignore`, `.chezmoitemplates/sandbox/credential-directories.json`, and guard entries in `Brewfile` or runtime settings need [Agent guard](.github/CONCEPTS.md#agent-guard). The Chrome launcher, browser entries in `.chezmoitemplates/mcp/servers.json` and `private_dot_pi/private_agent/modify_private_mcp.json`, and the Chrome Beta package need [Agent browser](.github/CONCEPTS.md#agent-browser).
- For Git identity, signing, and `private_dot_ssh/private_config`, read [Git identity and signing](.github/CONCEPTS.md#git-identity-and-signing). For glab, read [GitLab CLI configuration](.github/CONCEPTS.md#gitlab-cli-configuration) before inspection. Its deployed config.yml holds credentials. Inspect the modifier and template only. Never read, diff, or re-add the destination.
- For `.chezmoi.toml.tmpl` or any source that invokes mk, read [Identity and encrypted data](.github/CONCEPTS.md#identity-and-encrypted-data) and the [Credential-backed features](.github/CONCEPTS.md#credential-backed-features) consumer contract.
