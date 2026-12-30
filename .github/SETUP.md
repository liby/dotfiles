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
- Copy `~/.config/chezmoi/chezmoi.toml` from another Mac to the same path, for example with AirDrop. chezmoi then skips the private-settings prompts, whose answers it keeps nowhere else.
- Grant Terminal.app, and any terminal you use for later applies, Full Disk Access in System Settings > Privacy & Security. [Notification setup](../.chezmoiscripts/run_after_setup-macos-notifications.py) stops without it.

Both commands below apply my full setup. For a fork, replace `liby` with [your `owner/repo`](https://www.chezmoi.io/reference/commands/init/). Stay at the Mac for `sudo`, YubiKey prompts, the `twg` installer's terms, the first launch of Bob, Input Source Pro and Xnip, and GitLab and npm registry sign-in in the browser.

If chezmoi is already installed, use it directly.

```sh
chezmoi init --apply liby
```

Otherwise, use [chezmoi's bootstrap command](https://www.chezmoi.io/user-guide/daily-operations/#install-chezmoi-and-your-dotfiles-on-a-new-machine-with-a-single-command).

```sh
sh -c "$(curl -fsLS https://get.chezmoi.io)" -- -b "$(mktemp -d)" init --apply liby
```

If setup stops before it writes your files, fix the reported error and rerun the same command. After that, open a new terminal and run the command below. It runs every remaining step and lists all failures, so you can fix them together. [Script triggers](CONCEPTS.md#bootstrap) determine which steps run again.

```sh
chezmoi apply --keep-going
```

### Finish with an agent

Open Rex, start `claude` in a pane, sign in, and give it this prompt. It also works on a Mac that is already set up.

```text
Read "Checklist" in ~/.local/share/chezmoi/.github/SETUP.md and complete it on this Mac. Check each item first and skip what already passes. Do everything you can yourself, then give me one ordered list of what only I can do. When I am done, check those items again and report what passed, what failed and what you could not check.
```

### Checklist

1. `chezmoi apply --keep-going` ends without a failure. It needs a regular terminal for `sudo` and the YubiKey. Open any app that the notification step names, then apply again.
2. `mk list --store icloud` shows the [Maskey entries](CONCEPTS.md#credential-backed-features), and `mk doctor` passes. Missing entries are still syncing from iCloud Keychain.
3. Claude Code, Codex, Pi and `agy` are signed in.
4. `gh auth status` passes. Otherwise run `gh auth login -p https`. Pushes, private repositories and the background job need it.
5. `rexume status` responds and the Rex theme is Snazzy Soft. Otherwise keep one local Rex app open, reopened if it was running during setup, leave its server running and run [`setup-rex`](../dot_local/bin/executable_setup-rex) in a Rex pane outside the agent sandbox.
6. The user has trusted the Rex and Rexume hooks in Codex with `/hooks`.
7. `rex hosts check` reaches the other Mac. Otherwise run `rex server tailscale login` and have the user open the link.
8. Chrome opens `.html` files, and VS Code opens `.md`, `.json` and `.yaml` files, which Xcode takes over when it is installed. The user changes these in Finder with Get Info and Change All.
9. Xnip has a save folder, which the user picks in its settings.
10. The user has logged out and back in. Afterwards `launchctl print gui/$UID/com.liby.unattended-upgrades` finds the background job, and the input sources and keyboard shortcuts match [the macOS defaults script](../.chezmoiscripts/run_onchange_after_setup-macos-defaults.sh). If they differ, [rerun it](#rerun-a-setup-script).

Sign in to services in the [agent browser](CONCEPTS.md#agent-browser) only when a task needs them, because any local process can use its sessions, including access to other apps through your identity provider. Sign out of the identity provider afterwards unless a tool such as `snow` needs its session.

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

- Check retired files and fields for local changes before removing them. A clean `chezmoi status` [can miss obsolete settings](CONCEPTS.md#configuration-ownership).
- Apply, then [finish with an agent](#finish-with-an-agent). `chezmoi apply` skips the manual steps in the checklist.
- If `.chezmoi.toml.tmpl` changed, run [`chezmoi init`](https://www.chezmoi.io/reference/commands/init/) before applying to regenerate this Mac's configuration.
