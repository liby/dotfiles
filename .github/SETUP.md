# Setup

The full setup targets Apple Silicon Macs. Check that the [notification script](../.chezmoiscripts/run_after_setup-macos-notifications.py) supports your macOS major version before installing.

## Adapt it

To borrow a skill such as the [Git commit workflow](../dot_agents/skills/commit/), copy its directory into your agent's skills directory. Its files keep chezmoi's source names, so drop the `executable_` prefix from a bundled script and make it executable, as with the glab skill's `scripts/executable_ci-wait`.

For a full install, fork the repository and review `.chezmoi.toml.tmpl`, `Brewfile`, and `.chezmoiscripts/` before applying anything.

- Only my YubiKeys can decrypt the `*.asc` files. Replace the [encrypted data](CONCEPTS.md#identity-and-encrypted-data) and the GPG recipients in `.chezmoi.toml.tmpl`, or remove both along with the parts that use them.
- Repositories under `~/Code/GitLab/` or with an HTTPS remote on the private GitLab commit with the [GitLab identity](CONCEPTS.md#git-identity-and-signing). Change those rules in the [Git configuration](../dot_config/git/config.tmpl) if yours differ.
- Setup mounts a case-sensitive APFS volume at `~/Code`. If you already keep files there, [review the volume setup](../.chezmoiscripts/run_once_before_setup-case-sensitive-volume.py) first. It refuses to mount over a non-empty directory.
- Create the [Maskey entries](CONCEPTS.md#credential-backed-features) you need in your `icloud` store or adapt their consumers to your credential manager.

## Set up a new Mac

In Terminal.app, install Apple's [Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) before cloning the repository.

```sh
xcode-select --install
```

Wait for the installer to finish. Check that `xcode-select -p` prints a path and `git --version` prints a version.

- Sign in to the App Store so [mas can install the apps in `Brewfile`](https://github.com/mas-cli/mas#app-store-apple-account-requirements).
- Enable iCloud Keychain with the same Apple Account as your other Macs and let the Maskey entries sync.
- Have the answers to the private-settings prompts ready. chezmoi keeps them only in `~/.config/chezmoi/chezmoi.toml`, so copy them from another Mac's file.
- Grant Terminal.app, and any terminal you use for later applies, Full Disk Access in System Settings > Privacy & Security. [Notification setup](../.chezmoiscripts/run_after_setup-macos-notifications.py) stops without it.

Both commands below apply my full setup. For a fork, replace `liby` with [your `owner/repo`](https://www.chezmoi.io/reference/commands/init/). Stay at the terminal for private settings, `sudo`, YubiKey prompts, the `twg` installer's terms, and GitLab and npm registry sign-in in the browser.

If chezmoi is already installed, use it directly.

```sh
chezmoi init --apply liby
```

Otherwise, use [chezmoi's bootstrap command](https://www.chezmoi.io/user-guide/daily-operations/#install-chezmoi-and-your-dotfiles-on-a-new-machine-with-a-single-command).

```sh
sh -c "$(curl -fsLS https://get.chezmoi.io)" -- -b "$(mktemp -d)" init --apply liby
```

If setup fails, fix the reported error and rerun the same command. [Script triggers](CONCEPTS.md#bootstrap) determine which steps run again.

### After installation

Run `gh auth login -p https` to push to GitHub and fetch private repositories over HTTPS. The background job also needs this sign-in to update gh extensions.

Homebrew installs [Rex Snapshot](../Brewfile). Open one local Rex app, or reopen it if it was running during setup. Leave the server running. Run [`setup-rex`](../dot_local/bin/executable_setup-rex) once in a regular Rex pane outside the agent sandbox. In Codex, use `/hooks` to review and trust the Rex and Rexume hooks.

Start the [agent browser](CONCEPTS.md#agent-browser) with `chrome-agent` or open a Claude Code, Codex, or Pi session. Any local process can use its sessions, including access to other apps through your identity provider. Sign in to services in Chrome Beta only as needed. Sign out of the identity provider afterwards unless a tool such as `snow` needs its session.

## Common operations

Use [chezmoi's daily workflow](https://www.chezmoi.io/user-guide/daily-operations/) to edit and apply managed files. When troubleshooting this repository's bootstrap, run `chezmoi apply -v` to stream each script step's full output.

[Editing encrypted files](https://www.chezmoi.io/reference/commands/edit-encrypted/) requires a YubiKey and should not be delegated to an agent.

### Check caches after removing a worktree

The [weekly job](../private_Library/private_Application%20Support/com.liby.unattended-upgrades/executable_unattended-upgrades) prunes unused pnpm packages. Review Xcode's DerivedData separately. A generated workspace can disappear while its checkout is still in use.

With the Code volume mounted, set `removed` to the full path of the worktree you removed, without a trailing slash. Run this read-only check in zsh.

```zsh
removed=~/Code/worktrees/example
for data in ~/Library/Developer/Xcode/DerivedData/*(N/); do
  [[ -f $data/info.plist ]] || continue
  workspace=$(plutil -extract WorkspacePath raw -expect string "$data/info.plist") || continue
  [[ ! -e $removed && $workspace == "$removed"/* ]] || continue
  du -sh "$data"
  lsof -nP +D "$data"
done
```

Each match shows the directory size and any open files visible to `lsof`. Keep the directory if you see open files or errors, or if a build could still use it.

### Check saved sessions for exposed credentials

Close active sessions before running [`scan-session-secrets`](../dot_local/bin/executable_scan-session-secrets). It checks JSONL transcripts, compressed Codex rollouts, Claude Code tool results (`.txt`, `.json`), and Antigravity CLI databases and text files (`.txt`, `.log`, `.md`, `.json`). It saves no report. Keep the output private because paths can identify projects.

To check only a copy, run `scan-session-secrets --root codex=/path/to/copy codex`. Without the final `codex`, the other agents' stores are scanned too. Run `scan-session-secrets --help` for exit codes and how to read the results.

### Rerun a setup script

Check the source filename in [`.chezmoiscripts/`](../.chezmoiscripts/) and use the matching example. On a fresh init, status already shows `R` for every script. Plain `run_after_` scripts run on every full apply.

For `run_onchange`, [delete the target path from `entryState`](https://www.chezmoi.io/reference/commands/state/#delete). Drop the `run_onchange_before_` or `run_onchange_after_` prefix and any `.tmpl` suffix. This example reruns Git setup for a card GPG already knows.

```sh
target="$HOME/.chezmoiscripts/setup-gitconfig.sh"
chezmoi state delete --bucket=entryState --key="$target"
```

For `run_once`, delete the SHA-256 digest of the rendered script from `scriptState`. Scripts with identical contents share this key. This example reinstalls a missing Claude Code, Pi, or `twg` executable.

```sh
target="$HOME/.chezmoiscripts/install-agent-clis.sh"
key=$(chezmoi cat "$target" | shasum -a 256 | cut -d ' ' -f 1)
chezmoi state delete --bucket=scriptState --key="$key"
```

Apply prerequisites in [separate calls](CONCEPTS.md#bootstrap) first. After deleting the key, check that status shows `R` for the selected script, review the diff, then apply just that target to record the key again.

```sh
chezmoi status --exclude=encrypted "$target"
chezmoi diff --recursive --exclude=encrypted "$target"
chezmoi apply "$target"
```

Use a [bucket-wide reset](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions/#clear-the-state-of-all-run_onchange_-and-run_once_-scripts) only to rerun a whole class of scripts. Clearing `scriptState` reschedules every `run_once` script. Clearing `entryState` reschedules every `run_onchange` script, YubiKey setup included, and erases the records that keep the next apply from silently overwriting local edits, so save those first.

### Replace a signing key

If your new YubiKey carries a different key, insert it and [rerun each script](#rerun-a-setup-script) separately from an interactive terminal. Both use `run_onchange`.

1. Apply `setup-gpg-agent.sh` to import the new public key.
2. Apply `setup-gitconfig.sh` to regenerate the [Git signing configuration](CONCEPTS.md#git-identity-and-signing) from the card.

## Update an existing Mac

Review the commits since the last version applied on this Mac, including any upstream changes merged into a fork.

- Upgrade [agent-guard](CONCEPTS.md#agent-guard) to 0.8.33 or later before applying Claude Code settings. Earlier versions reject `--claude-sandbox-git` and block tool calls. The package installer skips upgrades.
- Check retired files and fields for local changes before removing them. A clean `chezmoi status` [can miss obsolete settings](CONCEPTS.md#configuration-ownership).
- Follow any new manual steps in [Set up a new Mac](#set-up-a-new-mac), including sign-ins. `chezmoi apply` skips these.
- If `.chezmoi.toml.tmpl` changed, run [`chezmoi init`](https://www.chezmoi.io/reference/commands/init/) before applying to regenerate this Mac's configuration.
