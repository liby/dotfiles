# Setup

The full setup targets Apple Silicon Macs. Before installing, compare your macOS major version with [the version set checked at the start of `main()` in the notification script](../.chezmoiscripts/run_after_setup-macos-notifications.py).

Some settings depend on my accounts, GPG keys, and filesystem layout: a `run_once` script creates a case-sensitive APFS volume mounted at `~/Code`, and Git uses a separate identity for repositories under `~/Code/GitLab/`. Adjust them for a different environment.

## Adapt it

To borrow a skill such as the [Git commit workflow](../dot_agents/skills/commit/), copy its directory into your agent's skills directory. Its files keep chezmoi's source names, so drop the `executable_` prefix from a bundled script and make it executable, as with the glab skill's `scripts/executable_ci-wait`.

For the full setup, fork the repository and adapt `.chezmoi.toml.tmpl`, `Brewfile` and `.chezmoiscripts/` before applying it. Only my YubiKey can decrypt the encrypted `*.asc` files. [Replace the ciphertext and GPG recipients](CONCEPTS.md#identity-and-encrypted-data) with your own, or remove them along with the parts that use them. The recipients are declared in `.chezmoi.toml.tmpl`.

Some features read credentials from [Maskey](https://github.com/Entwining/maskey). Create [the entries those features use](CONCEPTS.md#credential-backed-features) in your own `icloud` store, or adapt the features to your credential manager.

## Set up a new Mac

Open Terminal.app on the new Mac and install Apple's [Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/) before cloning this repository:

```sh
xcode-select --install
```

Wait for the installer window to finish, then confirm `xcode-select -p` and `git --version` both print something.

Sign in to the App Store before continuing so `Brewfile` can install its apps under [mas's account requirements](https://github.com/mas-cli/mas#app-store-apple-account-requirements). Turn on iCloud Keychain for the same Apple Account as your other Macs, so the [credentials in Maskey](CONCEPTS.md#credential-backed-features) reach this Mac before setup reads them. Keep Terminal.app open to enter private template values, respond to `sudo` prompts, use your YubiKey when needed, and finish the GitLab sign-in that opens in your browser.

Before running the setup command, grant Terminal.app Full Disk Access in System Settings > Privacy & Security > Full Disk Access for [automatic notification preferences](CONCEPTS.md#configuration-ownership). The terminal running later applies needs the same permission; without it, apply stops at the notification step and names the app to turn on. Apps that register for notifications later are configured on the next apply.

The commands below apply my full setup. To install your fork, replace `liby` with [your GitHub username and repository name in `owner/repo` form](https://www.chezmoi.io/reference/commands/init/).

If chezmoi is already installed, use it directly.

```sh
chezmoi init --apply liby
```

Otherwise, use [chezmoi's bootstrap command](https://www.chezmoi.io/user-guide/daily-operations/#install-chezmoi-and-your-dotfiles-on-a-new-machine-with-a-single-command).

```sh
sh -c "$(curl -fsLS https://get.chezmoi.io)" -- -b "$(mktemp -d)" init --apply liby
```

`-b` keeps the bootstrap binary temporary. `Brewfile` owns the chezmoi installation used and updated afterwards.

If setup fails, resolve the reported error and rerun the command you used to continue under [chezmoi's script lifecycle](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions/).

After setup, run `gh auth login -p https`: Git uses that sign-in over HTTPS to push to GitHub and to fetch private repositories, and the background upgrade job updates gh extensions only with it.

Homebrew installs [Rex Snapshot](../Brewfile). Open one local Rex app, or reopen it if it was running during setup. Leave the server running. Run [`setup-rex`](../dot_local/bin/executable_setup-rex) once in a regular Rex pane outside the agent sandbox. In Codex, use `/hooks` to review and trust the Rex and Rexume hooks.

In Google Chrome Beta, the [agent browser](CONCEPTS.md#agent-browser) that the first Claude Code or Pi session starts (or `chrome-agent` from a terminal), sign in to ChatGPT, your organization's identity provider, and the work services agents use; `snow` signs in again through that identity-provider session. Keep other personal accounts out of this browser: if you sign in to ChatGPT through Google, sign out of Google afterwards, which leaves ChatGPT signed in.

## Common operations

Use [chezmoi's daily workflow](https://www.chezmoi.io/user-guide/daily-operations/) to edit and apply managed files. When troubleshooting this repository's bootstrap, run `chezmoi apply -v` to stream each script step's full output.

[Editing encrypted files](https://www.chezmoi.io/reference/commands/edit-encrypted/) requires a YubiKey and should not be delegated to an agent.

### Rerun a setup script

Choose the installer by its source filename. For a `run_onchange` script, [delete its target path from `entryState`](https://www.chezmoi.io/reference/commands/state/#delete). The target name omits the `run_onchange_before_` or `run_onchange_after_` prefix and any `.tmpl` suffix. The following example reschedules `run_onchange_after_setup-gitconfig.sh.tmpl` for a signing card that is already set up.

```sh
target="$HOME/.chezmoiscripts/setup-gitconfig.sh"
chezmoi state delete --bucket=entryState --key="$target"
```

For a `run_once` script, the `scriptState` key is the SHA-256 digest of its rendered contents. To rerun the installer for a missing Claude Code or Pi executable, remove this key instead. Scripts with identical rendered contents share the key. Applying just the selected target runs that copy and records the key again.

```sh
target="$HOME/.chezmoiscripts/install-agent-clis.sh"
key=$(chezmoi cat "$target" | shasum -a 256 | cut -d ' ' -f 1)
chezmoi state delete --bucket=scriptState --key="$key"
```

On a fresh init, status marks every script with `R`. Plain `run_after_` scripts without `once_` or `onchange_` show `R` on every run. After either deletion, check that status marks the selected script for execution, review the script in the diff, then apply it. If one script depends on another, [apply each target separately in dependency order](CONCEPTS.md#bootstrap).

```sh
chezmoi status --exclude=encrypted "$target"
chezmoi diff --recursive --exclude=encrypted "$target"
chezmoi apply "$target"
```

Use [chezmoi's bucket-wide reset](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions/#clear-the-state-of-all-run_onchange_-and-run_once_-scripts) only to reschedule a whole class. Clearing `scriptState` reschedules all `run_once` scripts. Clearing `entryState` reschedules all `run_onchange` scripts, including GPG setup that requires the YubiKey, and erases the last-write records that protect local edits. Preserve those edits before clearing the bucket because the next default apply can overwrite them without prompting. Be ready for interactive steps before a full apply.

## Update an existing Mac

When updating an existing Mac or merging upstream into a fork, review commits since the version last applied on that machine for retired paths and fields. Check their current contents before removing them, keeping any local changes you still need. Applying the new source [does not clean up all retired configuration](CONCEPTS.md#configuration-ownership), even when `chezmoi status` is empty.

Also look in those commits for one-time steps added to [Set up a new Mac](#set-up-a-new-mac), such as a sign-in or a setup command, and do them on this machine: applying the source does not perform them.

If `.chezmoi.toml.tmpl` changed, run [`chezmoi init`](https://www.chezmoi.io/reference/commands/init/) before applying to regenerate this machine's configuration.
