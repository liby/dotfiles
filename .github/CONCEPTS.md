# Repository concepts

## Bootstrap

The scripts in [`.chezmoiscripts/`](../.chezmoiscripts/) have no ordering prefixes. If a script depends on another in the same phase, check that dependency before writing. A targeted apply runs only the named scripts, in target-path order. Apply input files separately first, since even an `after` script runs before files named in the same call.

Edit provisioning scripts only when a rerun is in scope. `run_once` and `run_onchange` track [rendered contents](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions/#understand-how-scripts-work), including comments and the `Brewfile` hash in its installer. Removing a tool by hand leaves the trigger unchanged, so [reschedule its installer](SETUP.md#rerun-a-setup-script).

Use [`step`](../.chezmoiscripts/.lib/step.zsh) for external commands that print progress or no-op notices. Leave quiet and interactive commands unwrapped, including `brew bundle`, `sudo`, browser sign-in, GUI launches, and YubiKey operations. Editing the sourced library leaves script triggers unchanged. Add `step` to an interactive installer only when another change already requires a rerun.

The agent and dev tool installers run `after` file synchronization because proto resolves versions from the deployed [`.prototools`](../dot_proto/dot_prototools). The agent installer runs first, so it installs Node.js through proto before installing Pi.

GPG setup runs `before` file synchronization, after Homebrew installs GnuPG, because chezmoi needs the YubiKey to decrypt files. A daemon started by a sandboxed client inherits its sandbox and cannot reach the card, so `no-autostart` in `~/.gnupg/common.conf` leaves gpg-agent and keyboxd to launchd. This also prevents dirmngr from starting for keyserver lookups. Setup imports the public key over HTTPS from the URL on the card.

At login and periodically afterwards, the LaunchAgents start missing daemons and replace those running from an old GnuPG keg. A library upgrade can leave that keg unchanged, so the GPG script also tracks linked kegs and restarts the daemons on the next apply.

The `run_once` script provisions one case-sensitive `Code` volume in the APFS container holding `$HOME`. It mounts by UUID at `~/Code` through `vifs` and reuses a matching mount. It never unmounts a volume or covers existing files. A conflicting mount or a volume mounted elsewhere stops setup. Later applies do not reconcile drift. APFS, Disk Arbitration, and reboot behavior need manual checks.

## Package and tool ownership

Choose the installer and updater according to how long a tool can wait for new releases.

- Coding agents track current releases. The vendor installers supply Claude Code and Pi. Claude Code updates itself. The unattended job updates Pi and its extensions separately and upgrades the `antigravity-cli` and `codex` casks in [`Brewfile`](../Brewfile). The `antigravity-cli` cask disables automatic updates in `agy`.
- `Brewfile` installs `ctx7`, `oracle` (from `steipete/tap`) and the service CLIs the `ops` skill uses, except `twg`. The agent installer supplies `twg` and the unattended job upgrades it. The [setup script](../.chezmoiscripts/run_onchange_after_install-gh-extensions.sh) installs gh extensions at apply time because Claude Code's sandbox cannot write to gh's extension directory. Installation can precede the [gh sign-in needed for background upgrades](SETUP.md#after-installation).
- Background development tools are pinned in `.github/dev-tools` and bumped by Renovate behind a release-age window.
- Proto manages Node.js, Bun, pnpm and Go. Rustup manages Rust. This setup applies no pins or release-age window to those runtimes. Keep proto's shims ahead of Homebrew so a CLI's Node.js dependency cannot override a project's choice.
- GUI and daily-use apps are `Brewfile` casks, and App Store-only apps are `mas` entries.

The installer runs [`brew bundle --no-upgrade`](https://docs.brew.sh/Manpage#bundle-subcommand). The [unattended job](../private_Library/private_LaunchAgents/com.liby.unattended-upgrades.plist.tmpl) handles upgrades and also runs at login or reload. The [registration script](../.chezmoiscripts/run_onchange_after_setup-unattended-upgrades.sh.tmpl) hashes the LaunchAgent and its [helper](../private_Library/private_Application%20Support/com.liby.unattended-upgrades/executable_unattended-upgrades), so editing either reloads the job. Editing `Brewfile` alone does not. The helper has its own executable path so Login Items can name the job. App Store update preferences stay machine-local.

Both installation and upgrades clear quarantine on the Codex cask's executables. Approving the CLI does not cover its helpers or their replacements.

Casks with their own updater stay out of the job through Homebrew's [`HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS`](https://docs.brew.sh/Manpage#environment) set in [`dot_homebrew/brew.env`](../dot_homebrew/brew.env), so Homebrew uses the casks' own `auto_updates` declarations instead of a second list in this repository. Keep `XDG_CONFIG_HOME` unset while that file lives at `~/.homebrew/brew.env`, and keep `--greedy` out of the job.

One `run_onchange` installer installs the proto-declared tools and then reconciles each [`.github/dev-tools`](dev-tools/) declaration independently, without pruning machine-local tools; do not split it. Keep the `resolve` check for Renovate updates. Renovate groups these declarations with other dependencies, so a file-scoped `ignoreTests` can become branch-level configuration on a mixed group. Claude Code’s Rust plugin runs [`~/.local/bin/rust-analyzer`](../dot_local/bin/executable_rust-analyzer), which takes the stable toolchain's server in every project.

Background tools can share a release-age window because none needs immediate updates. The delay gives maintainers time to withdraw compromised releases. For npm and PyPI, [Renovate](renovate.json) must wait at least as long as the installer or it can pin a version the installer rejects. Only Renovate enforces the window for mbx and gopls because mbx installs from an exact GitHub release and the Go module proxy has no age filter.

The installer passes the window from [`uv.toml`](../dot_config/uv/uv.toml) directly to `uv tool install` so it works even when uv cannot find the deployed file. Some npm processes never inherit `.zshenv`, so the installer uses `npm config set` to persist the policy in `~/.npmrc`. The file stays out of source because it can hold registry tokens.

Keep the same release-age window for project dependencies in npm, uv, pnpm ([`config.yaml`](../private_Library/private_Preferences/pnpm/config.yaml)), Bun ([`.bunfig.toml`](../dot_bunfig.toml)) and Cargo ([`config.toml`](../dot_cargo/config.toml)). Use a per-command override when a project needs a newer version. npm's `allow-git=none` keeps git dependencies, which have no publish time, from bypassing the window.

`Brewfile` owns the `proto` executable. Proto's [self-upgrade](https://moonrepo.dev/docs/proto/commands/upgrade) installs a copy under `$PROTO_HOME/bin` that shadows Homebrew on this PATH, and its standalone installer is no fallback.

mbx is the machine's Cargo build cache: [`dot_zshenv`](../dot_zshenv) puts its Cargo shim ahead of `~/.cargo/bin`, so projects and agents need no mbx steps. Keep rustup's default on stable and pin a dated nightly where a project needs one, because the background job would advance a bare nightly daily and invalidate its cached outputs. The store is `~/Code/.mbx`, on the checkouts' volume for cheap moves and clones; keep Cargo's default target location so outputs join [mbx's managed-target lifecycle](https://mr-boxington.jdx.dev/managed-targets). Moving the [cache directory](https://mr-boxington.jdx.dev/configuration) on an existing machine needs an explicit migration, or the old store falls outside collection. To check suspect outputs, run [mbx verification](https://mr-boxington.jdx.dev/troubleshooting) with `MBX_VERIFY=1` in a fresh target directory so Cargo compiles the units.

Squirrel keeps learned words beside the rime-ice files in `~/Library/Rime`. Test [the local Rime patches](../private_Library/Rime) in a temporary user data directory holding copies of the schemas, dictionaries, Lua modules, OpenCC data, and patches, with Squirrel's bundled `Contents/SharedSupport` as the shared data directory: using `~/Library/Rime` for either can trigger LevelDB repair on a personal dictionary that Squirrel has open.

## Repository validation

The [validation workflow](workflows/validate-repository.yml) runs portable checks on Ubuntu for every pull request and push to `main`. For slow or platform-specific checks, [list the tests and every input that can change their result](ci.ts) so relevant pull requests run them. The default branch requires an up-to-date pull request, so those checks need no second run after merge. Keep a behavior test beside its owner when chezmoi ignores the test filename; [`.github/tests`](tests/) holds only repository-only tests that cannot live beside a managed source.

Keep portable hook tests in `contracts`. The macOS `hooks` job checks login shell PATH ordering with Homebrew, the statusline with macOS system tools, and the scanner with Homebrew’s gitleaks. Keep `resolve` on macOS because it runs the Apple Silicon mbx binary.

Add a check only for a realistic change whose failure would surface after merge and apply or go unnoticed, such as a broken Renovate pin that automerges or a hook that stops running. Test a requirement or derive expectations from the source that owns it. Copying current values, wording, or help text makes harmless edits fail.

The following checks stay outside CI.

- Installed CLI behavior. Verify a skill's commands against the installed CLI when editing it because tools update independently of this repository.
- Runtime enforcement of skill frontmatter. The [skill registry test](../dot_agents/skills/skills.test.ts) checks frontmatter against the loading rules of Claude Code, Codex, and Pi. Whether a runtime honors a value in `allowed-tools` needs a check in that runtime. [Keep skill descriptions enabled in Codex](../.chezmoitemplates/codex/config.toml) so the model can tell when to use each skill. Check the catalog the model receives when testing routing.
- Credential-path policy, which the [agent guard](#agent-guard) package owns and tests. The guard cannot see file bodies a diff prints, so the review skill keeps changed secret-bearing files out of its diffs.
- Prose content, such as which routes `AGENTS.md` lists or whether text restated for another reader still matches its source: a test cannot tell a deliberate rewrite from a mistake, so reviewers check it directly.
- Template rendering. The scoped `chezmoi diff` before each commit renders every changed target on the machine that applies it, so a CI render would need synthetic data and catch nothing that diff misses.
- Anything that needs the Keychain, the YubiKey, a signed-in account, or a fresh machine; those stay manual checks on the Mac.

Keep the workflow unfiltered because GitHub leaves [checks skipped by workflow-level path filters](https://docs.github.com/en/pull-requests/how-tos/merge-and-close-pull-requests/troubleshooting-required-status-checks#handling-skipped-but-required-checks) pending. The ruleset requires only `required`, which runs even after a dependency fails. It checks each selected job for success because a skipped job can otherwise satisfy a required check.

Reference actions by version tag and run `gh actions-lock` after adding a workflow or changing a `uses`: [`actions.lock`](workflows/actions.lock) binds tags to commits for the workflows it lists, and Renovate regenerates it, which would replace digest pins. Keep `permissions` read-only, disable checkout credential persistence, cancel superseded runs per ref, and give every job a finite timeout. The exception is [`rerun-unacquired-jobs`](workflows/rerun-unacquired-jobs.yml), which checks out nothing, needs `actions: write` to rerun the jobs GitHub cancelled without ever giving them a runner, and cancels nothing because all its runs share the default branch's ref. Extract a reusable workflow for a complete job shared by several callers, or a composite action for a meaningful repeated step sequence; isolated fields and a single checkout step stay inline.

## Configuration ownership

Codex, Claude Code, and other applications write runtime state into their configuration, so [`modify_` sources](https://www.chezmoi.io/reference/target-types/#modify-file) manage selected fields and preserve the rest. Establish ownership from the application's writers, not the file's shape. Replace subtrees that source fully owns, so removed fields disappear; preserve application-owned fields in shared subtrees through an overlay or explicit exceptions. An overlay keeps undeclared fields, so removing a declaration does not retire its live value.

[Clean up retired paths and fields on each Mac](SETUP.md#update-an-existing-mac) so the repository keeps no history of deletions in [`.chezmoiremove`](https://www.chezmoi.io/reference/special-files/chezmoiremove/).

The JSON and TOML modifiers emit their input unchanged when its parsed values already match, so neither an application's formatting nor a fragment's key order shows as drift. A fragment embedded in a script, such as [`codex/requirements.toml`](../.chezmoitemplates/codex/requirements.toml), is part of that script's trigger hash, so reordering it reruns the script.

Source manages portable, durable preferences, including interaction habits, that should match across machines. It leaves a matching convenience default implicit unless an explicit value enforces a repository boundary or counters observed write-back drift. Generated runtime state, machine-specific paths, and settings synchronized elsewhere stay with their own systems.

The [macOS defaults script](../.chezmoiscripts/run_onchange_after_setup-macos-defaults.sh) owns the Apple UI and power preferences. Its whole-array writes drop a Dock tile, stack, or input source added by hand, and its input source, language, and appearance values apply at the next login. The [app setup script](../.chezmoiscripts/run_onchange_after_setup-apps.sh) owns third-party preferences written with `defaults` and registers login items through System Events, which writes the Login Items database rather than a preference domain. A single fixed archived value, such as Xnip's shortcut, is written by that script as data; Input Source Pro, which stores many archived values and offers a readable export, is imported from [that export](../.chezmoitemplates/input-source-pro/settings.json) by [a script](../.chezmoiscripts/run_onchange_after_import-input-source-pro.sh.tmpl) that runs when the export changes and replaces the app's settings without the confirmation its own import dialog asks for.

The [notification script](../.chezmoiscripts/run_after_setup-macos-notifications.py) edits usernoted's group container, which requires [Full Disk Access for the terminal host](SETUP.md#set-up-a-new-mac). Apps registered later pick up the policy on the next apply. The script remembers pending reloads across applies because stored values alone cannot show whether usernoted adopted them. Reloading can dismiss visible banners.

Check the private flag layout against System Settings before supporting another macOS major version. Updating one app rewrites the entire `apps` array. We accept the risk of overwriting a concurrent registration or preference change, even for an app outside the policy.

### Shell startup

[zsh loads its startup files at different times](https://zsh.sourceforge.io/Doc/Release/Files.html#Startup_002fShutdown-Files). Exports that agents and chezmoi scripts need, and toolchain directories that must precede Homebrew, go in [`~/.zshenv`](../dot_zshenv), independent of interactive startup and agent shell snapshots. [`~/.zprofile`](../dot_zprofile) sets up Homebrew and OrbStack for login shells and restores toolchain precedence after macOS's `path_helper`; [`~/.zshrc`](../dot_zshrc) holds interactive settings.

Claude Code's Bash tool and Pi run Homebrew bash, selected by [`CLAUDE_CODE_SHELL`](../.chezmoitemplates/claude/settings.json) and [`shellPath`](../.chezmoitemplates/pi/settings.json), because models write bash, and under zsh, unmatched globs, `=` expansion, and unsplit variables broke some of those commands silently. Codex uses the login zsh here. These bash processes inherit PATH and exports from the zsh that launched the agent and read no zsh startup files; the launchd helper inherits neither and sets its own environment. Keep proto's shim directory on PATH in `~/.zshenv`: `proto activate` updates PATH only from zsh's prompt and directory hooks, so an agent that inherits an activated PATH keeps the launching project's tool versions after it changes directories.

### Codex configuration

The [Codex modifier](../dot_codex/modify_private_config.toml) overlays the [managed settings](../.chezmoitemplates/codex/config.toml) on [user configuration](https://developers.openai.com/codex/config-reference/). It replaces `plugins`, `permissions.development`, and each declared `mcp_servers` table. While `default_permissions` is set, it removes `sandbox_mode` and `sandbox_workspace_write` because those legacy selectors can override the profile.

A stale transport field can invalidate the whole file. Only Desktop's generated `node_repl.env` and `node_repl.env_vars` survive replacement of a declared server. Desktop can write its runtime tables again after apply. Removing a whole server from source still requires [local cleanup](SETUP.md#update-an-existing-mac).

With `apps._default.enabled = false`, list only enabled apps. An apply clears `enabled` overrides for unlisted apps but preserves their permissions and tool settings. Leave `model` and `model_reasoning_effort` to each machine.

Keep the bundled `computer-use` and `unified-computer-use` plugins enabled. The latter provides Desktop's `cua_repl`. Omit the legacy `mcp_servers.computer-use` entry because it can override the plugin and [conflict with Desktop](https://github.com/openai/codex/issues/24387#issuecomment-4531286877). The `code-review` plugin stays disabled so `gh` and `review` remain the designated route for GitHub review comments and merges.

Desktop saves registered preferences under `[desktop]` and removes their legacy copies after migration, so manage a registered preference in `config.toml` and keep [the global-state fragment](../.chezmoitemplates/codex/global-state.json) for persisted atoms that have no registered setting. Its [modifier](../dot_codex/modify_dot_codex-global-state.json) overlays them onto `~/.codex/.codex-global-state.json` and leaves every other entry to Desktop. These keys are Desktop internals, not the public schema, so verify the installed app before changing them, and change them in the UI or apply that target while Desktop is stopped, because a running Desktop can overwrite an external apply with its in-memory values.

Keep `approval_policy = "on-request"`, `approvals_reviewer = "auto_review"`, and the sole custom profile `default_permissions = "development"` together. [`.chezmoitemplates/codex/requirements.toml`](../.chezmoitemplates/codex/requirements.toml) constrains that tuple because [Desktop's saved agent mode can override the approval settings in `config.toml`](https://github.com/openai/codex/issues/33552). The constraint removes the built-in modes, Full Access included. Restart Desktop after changing that file because we have only verified that it takes effect on startup. The file also registers the hooks in `~/.codex/managed-hooks`, where [`guard-bash`](../dot_codex/managed-hooks/executable_guard-bash) is the only `PreToolUse` Bash hook and hands each event to the [agent guard](#agent-guard). The [Codex requirements script](../.chezmoiscripts/run_onchange_after_setup-codex-requirements.sh.tmpl) installs it as root-owned `/etc/codex/requirements.toml` and needs sudo, so apply it from an interactive terminal.

The `development` filesystem profile stays standalone, and its comments give the reasons for its write list and for denying no reads, which leaves the shared denied reads to the [agent guard](#agent-guard). Any other write, such as a linked worktree's shared Git directory in another checkout, goes through an approved escalation, which runs the command outside the sandbox. Its exact read-only `.git/config` and `.git/hooks` entries under each workspace root match what Claude Code and Pi deny, but a static entry cannot follow a linked worktree's shared Git directory, so that directory stays unprotected where the profile makes it writable. The profile copies no per-tool cache lists and grants no broad command allows. Commands in [`sandbox/excluded-commands.json`](../.chezmoitemplates/sandbox/excluded-commands.json) become `prefix_rule` `allow` entries in [`dot_codex/rules`](../dot_codex/rules), which run a call starting with those words outside the sandbox without escalation or auto-review, Pi renders the same list as its `excludedCommands`, and Antigravity CLI renders it as `command` rules. An entry belongs there when the sandbox breaks a routine operation of the command, such as listing processes or querying a registry, and every operation reachable through its words is acceptable unreviewed; Claude Code's `sandbox.excludedCommands` still sends calls to its classifier, so it can exclude whole programs. `docker` passes that test as a whole program because the Docker socket in the shared socket list already lets a sandboxed client have the daemon mount and write any path. Filesystem capability is not authorization: the shared instructions' Protected Inputs decide when a credential or environment file may change, and the capability does not authorize remote Git or secret-bearing chezmoi operations.

The [Browser modifier](../dot_codex/browser/modify_config.toml) overlays [its template](../.chezmoitemplates/codex/browser/config.toml) on the full-CDP and upload allowlists Desktop writes there, granting no-prompt full-CDP control on purpose so an agent run needs no one at the keyboard. Keep `~/.codex/plugins/cache/openai-bundled/browser` as the only extra read-only path, so the trusted worker can load Desktop's Browser service: without it, Chrome fails trusted RPC path validation ([openai/codex#40254](https://github.com/openai/codex/issues/40254)), and a `private_` or `readonly_` source or `chmod` does not create a trusted permission root. Remove the exception only after deleting the source rule, applying, fully restarting Desktop, confirming the effective permission table no longer contains the rule, and seeing the first Chrome initialization of a fresh task succeed without a prior attempt or retry.

`features.network_proxy = true` enforces the profile's domain and Unix socket rules for sandboxed commands. Claude Code, Codex, and [Pi's command sandbox](#pi-configuration) render their shared domains and sockets from [`sandbox/allowed-domains.json`](../.chezmoitemplates/sandbox/allowed-domains.json) and [`sandbox/allowed-unix-sockets.json`](../.chezmoitemplates/sandbox/allowed-unix-sockets.json); Claude Code and Pi also render the other lists there. Keep `allow_local_binding` for development servers and browser SSO callbacks. It also disables the proxy's private-address check, so an allowed hostname can reach a private address. The allowlist still applies to proxied requests. Direct LAN connections can fail in the OS sandbox without a proxy denial. Web search, MCP, Browser, and Computer Use have separate network controls. Restart Desktop after changing the proxy feature.

An incidental network request that Claude Code reports as a sandbox violation can stop the whole command in Codex. Turn off a tool's own telemetry, update check, or platform probe with its switch in [`dot_zshenv`](../dot_zshenv), which every agent started from a terminal inherits. Only a request with no such switch is a candidate for the shared allowlist under its [admission rules](../.claude/rules/claude-code-settings.md#sandbox), and a switch stays set when its host is allowed for another request.

`cli_auth_credentials_store` and `mcp_oauth_credentials_store` stay on explicit `keyring`, because `auto` may fall back to plaintext files. Before activating this on another machine, confirm the existing login with a credential-safe status check against that exact store; agents never migrate, rewrite, or delete the real store.

`features.daemon_auto_start = false` keeps each TUI on its own embedded app server: a shared daemon runs every attached session's hooks and tool commands with the environment of the terminal that started it, so the [Rex hook](#rex-integration) reports the wrong pane or none and `REX_*` in tool commands names another pane ([openai/codex#48500](https://github.com/openai/codex/issues/48500)). A TUI still attaches to a daemon that is already running, and stopping that daemon leaves its TUIs offline. To retire one, wait until none of its sessions is working, quit each attached TUI and keep the `codex resume <id>` it prints, run `codex app-server daemon stop`, and resume each session in the pane it came from.

### GitLab CLI configuration

[`GLAB_CONFIG_DIR`](../dot_zshenv) puts `config.yml` in `~/.config/glab-cli`, where Claude Code and Pi can save refreshed tokens without write access to the macOS default under `~/Library/Application Support`. The [modifier](../dot_config/private_glab-cli/modify_private_config.yml) manages only the [top-level preferences](../.chezmoitemplates/glab/config.yml), leaving sign-in state to glab.

The [setup script](../.chezmoiscripts/run_onchange_after_setup-glab.sh.tmpl) opens browser sign-in only if glab has never signed in to that host. [Rerun it](SETUP.md#rerun-a-setup-script) after changing the OAuth application ID or registry domains in Maskey. Docker keeps glab as the credential helper for domains removed from that list.

glab refuses to refresh tokens it cannot save. Codex's sandbox blocks the shared-memory write needed to update the Keychain, so glab stores tokens in plaintext in `config.yml` to refresh without escalation. The Keychain would protect backups without limiting agents' access through glab. Each refresh invalidates the previous tokens, but someone with a current copy can refresh first and keep the session.

If refresh fails with `invalid_grant`, use the setup script's login command. Bare `glab auth login` puts tokens back in the Keychain.

### Pi configuration

`~/.pi/agent/models.json` and `keybindings.json` are fully managed, while `settings.json` and `mcp.json` there are partially managed. The [MCP modifier](../private_dot_pi/private_agent/modify_private_mcp.json) replaces each server the [shared MCP fragment](../.chezmoitemplates/mcp/servers.json) declares and keeps servers added with `pi mcp add`, so an apply also undoes exposure or enabled changes that `/mcp` saved to a declared server. The [settings modifier](../private_dot_pi/private_agent/modify_private_settings.json) replaces each top-level key the [settings fragment](../.chezmoitemplates/pi/settings.json) declares, including the whole `modelThinkingLevels` map, so applies overwrite UI-saved startup and per-model defaults on purpose to keep devices alike. Temporary `/model` and `/thinking` selections stay available. After applying settings, run `/reload` and select the model again with `/model` to activate the thinking defaults; resuming a session can restore its recorded model and level.

We set `defaultProjectTrust` to `"always"` so Pi [loads project resources](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/security.md#how-pi-chooses-a-trust-decision) without prompting when no other trust decision applies. A trusted project can change which extensions load.

`tuiMode = "fullscreen"` keeps the input box in place while the conversation scrolls. [`dot_zshenv`](../dot_zshenv) sets `PI_CLIPBOARD_OSC52=1` so a selection copied in a remote Rex pane reaches the Mac displaying it. `fullscreenCopyOnSelect = false` keeps a selection from replacing the clipboard, and [`keybindings.json`](../private_dot_pi/private_agent/private_keybindings.json) adds Cmd+C to Pi's copy. Fullscreen Pi handles mouse selection itself, so Rex's [quote action](https://github.com/Entwining/rex-plugins#quote_selection) needs the [Pi extension](https://github.com/Entwining/pi-extensions) to quote it.

[`enabledModels`](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/settings.md#model-and-thinking) scopes startup selection and model cycling to `rc-gateway/**` and the `anthropic` models from [the same list](../.chezmoitemplates/pi/model-overrides.json) that supplies `modelOverrides`. Start a new session (`/new` or a new `pi` process) after changing this scope, because `/reload` does not activate it, and keep `**` in the gateway pattern because its model IDs contain a slash.

Enable codemode for classifier work. Override only TypeSafe authentication to keep Pi's built-in classifier catalog and System One protocol adapter.

For `rc-gateway`, derive [`thinkingLevelMap`](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/models-configuration.md) from the entry with the same id under `vercel` in the [models.dev catalog](https://models.dev/api.json): the route fronts Vercel AI Gateway, whose [reasoning mappings](https://vercel.com/docs/ai-gateway/models-and-providers/reasoning#how-reasoning-is-mapped) make a successful response no proof that the requested effort was honored. Map each listed `effort` to the Pi level of the same name and `none` to `off`, encode unsupported levels as Pi's map definition says, never alias levels, and keep preferred defaults in `settings.json`.

`contextWindow` in [`private_models.json.tmpl`](../private_dot_pi/private_agent/private_models.json.tmpl) and the shared overrides sets a working budget within the route's limit. The default of 400000 lets Pi compact before long-context quality degrades. Keep it well above [`compaction.reserveTokens`](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/compaction.md) or set `compaction.modelOverrides["provider/modelId"]`.

The gateway pins one provider per model, but its `/models` entry can describe another provider. Use the pinned provider's row in Vercel's per-model endpoints list for the route cap and pricing.

- Set `maxTokens` to the smallest of the working budget, the model owner's documented output limit if available, and the route cap.
- Convert base prices to USD per million tokens for `cost`. Use zero for unlisted rates. Omitting `cost` hides Pi's session estimate.

Check rendered limits with `pi --list-models rc-gateway`. Verify reasoning levels separately.

The [Pi extensions package](https://github.com/Entwining/pi-extensions) owns the tests and releases of its extensions; the [reminders](#shared-agent-instructions) extension stays here because it renders the shared reminder texts. [`run_onchange_after_install-pi-extensions.sh`](../.chezmoiscripts/run_onchange_after_install-pi-extensions.sh) installs that Git package after the CLI installer and leaves registration to Pi, preserving other packages and their resource filters.

The [Pi policy template](../private_dot_pi/private_agent/extensions/sandbox.json.tmpl) builds `~/.pi/agent/extensions/sandbox.json` from the shared lists, including the [command exclusions](#codex-configuration). To protect agent settings, it omits Claude Code's extra write access to `~/.claude` and `~/.codex`. It protects Claude Code's task output from changes before the orchestrator reads it. [The sandbox extension](https://github.com/Entwining/pi-extensions/blob/main/docs/usage.md#os-sandbox) handles command matching, approvals and sandbox startup failures.

Set `httpIdleTimeoutMs` to match the gateway's wait for response headers. Gemini requests have taken over five minutes to return the first token.

Pi's `shellCommandPrefix` sets `GIT_EDITOR=true` for the `bash` tool and `!` commands so Git uses the default message or fails instead of waiting for an editor.

Pi's `npmCommand` exempts the whole `@earendil-works/*` scope from npm's [release-age window](https://docs.npmjs.com/cli/v11/using-npm/config/#min-release-age-exclude), because Pi pins sibling packages from the same release and they must update together; third-party packages keep the window. The extensions package checks its development pins with the same window and exemption, because Git package installation resolves them too.

Credentials, sessions, installed packages, and recorded trust decisions under `~/.pi/agent` stay runtime-owned, so never adopt the directory wholesale. Both managed source directories stay `private_` to keep mode `0700`.

### Antigravity CLI configuration

Each Mac keeps its own model and trusted folders. The [settings modifier](../dot_gemini/antigravity-cli/modify_private_settings.json) overlays [appearance, usage indicators, and permissions](../.chezmoitemplates/antigravity/settings.json). The [hooks modifier](../dot_gemini/config/modify_private_hooks.json) replaces only `dotfiles` in `~/.gemini/config/hooks.json`. The desktop app and IDE share this registry, so the [CLI adapter](../dot_gemini/antigravity-cli/private_hooks.ts.tmpl) skips their transcripts.

Leave `agentMode` unset: its default, `auto`, already reads outside the workspace, sandboxes commands, and reviews the ones that must leave the sandbox. The managed permissions cover the runs without it. When the account's experiments load slowly at startup, `agy` 1.6.2 falls back to `default` mode, where `agy -p` denies an ordinary read or command and still exits 0. The [sandbox](https://antigravity.google/docs/sandbox) hides `~/.config` from commands even under `read_file(*)`. Without its own entry, Git misses its included configuration and `gh` fails to start. The [guard](#agent-guard) still refuses reads of the credential files it knows there. The wildcard exposes `~/.zsh_history` to sandboxed commands without the shared denied reads. The shared [write](../.chezmoitemplates/sandbox/allowed-write-paths.json) and [domain](../.chezmoitemplates/sandbox/allowed-domains.json) lists become `write_file` and `read_url` rules, which `agy` [compiles into its sandbox](https://antigravity.google/docs/permissions) and also applies to its own file and web tools. The template skips the globbed `/private/tmp` entries because `agy` ignores globs and already lets sandboxed commands write there.

The [shared exclusions](#codex-configuration) become `command` rules, which let a call leave the sandbox without review, as in Codex and Pi. The `agy` 1.6.2 sandbox also refuses every shared Unix socket, even one named in a `write_file` rule, and hides the Keychain sign-in of `gh`. The template therefore adds rules for the commands that need them: `gh`, `mk`, `rex`, `rexume`, and the Git commands that sign commits or tags. In Pi these run unreviewed inside the sandbox, whose Docker and Rex sockets already reach outside it. `git push` still goes to review. The [guard](#agent-guard) checks every command first, with or without a rule. Remove the added rules once `agy` can open the sockets and the [Keychain](https://github.com/google-antigravity/antigravity-cli/issues/1926) to sandboxed commands.

### Oracle configuration

The [config modifier](../private_dot_oracle/modify_private_config.json) overlays the keys in its [template](../.chezmoitemplates/oracle/config.json) onto `~/.oracle/config.json` and leaves the rest to each machine; `browser.chatgptUrl` stays machine-local because this repository is public. The template gives hand-run Oracle the attach and model-selection choices of the [oracle skill](../dot_agents/skills/oracle/SKILL.md), points `browser.remoteChrome` at the [agent browser](#agent-browser), and keeps the browser in the background and notifications off, because the agent that starts a run waits for its result.

## Rex integration

### Setup and configuration ownership

Reopening Rex applies the [app preferences](../.chezmoiscripts/run_onchange_after_setup-rex.sh) without restarting the server or its programs. Rex manages themes and session state. Remote Control stays on for theme import and agent actions. Clients with server access can already run commands.

Edit key bindings in [init.lua](../dot_config/rex/init.lua) and actions in [Rex Plugins](https://github.com/Entwining/rex-plugins). The [first apply after 24 hours](../.chezmoiexternal.toml) can pull new plugin code without a change to `init.lua`, so every full apply [reloads the configuration](../.chezmoiscripts/run_after_reload-rex-config.sh) on a running server. Use `chezmoi apply -R` to pull immediately.

The Mac where you press `Cmd+W` or `Option+Cmd+W` runs the [close confirmation](https://github.com/Entwining/rex-plugins#confirm_close), even for a remote pane. Native close buttons and menus bypass it and can close an idle agent without asking.

### Agent integration

Rexume's installer needs write access to `~/Library/LaunchAgents`. Its daemon inherits the PATH of the pane that ran [`setup-rex`](../dot_local/bin/executable_setup-rex) and uses it to find `codex` for notifications.

Keep the Rex and Rexume hook commands in [Claude's settings](../.chezmoitemplates/claude/settings.json) and [Codex's hooks](../dot_codex/hooks.json) exactly as their installers generate them. In Codex, keep Rexume after Rex. Inserting a hook before a trusted one prompts for trust again.

Apply replaces Claude's `enabledPlugins` and `extraKnownMarketplaces` in full, so both the Rexume plugin and its marketplace must be declared here. Rexume installs the plugin files, Pi extension and LaunchAgent.

Rex's community MCP server, `superlogical`, connects only in projects that work on Rex, so other projects' sessions neither load its tools nor ask for its sign-in. No MCP configuration file is shared across runtimes, so this repository, Rexume and Rex Plugins each declare it in `.mcp.json` for Claude Code, `.codex/config.toml` for Codex and `.pi/mcp.json` for Pi; Codex and Pi read these only in trusted projects. Each `.claude/settings.json` approves the server, which Claude Code would otherwise ask about once per checkout, and allows its read-only tools without review.

Rex and Rexume install [their own skills](#managed-skill-registry). Turning off **Integrate with available agents** removes Rex's skill, but the next apply restores the hooks. To disable the integration, remove its hooks from both configurations too.

**Let agents name sessions** stays off because Rex would ask every worker to rename the shared session. The coordinator names it instead. Keep the preference, `setup-rex` and both agents' session-start hooks in sync.

[Codex's embedded app server](#codex-configuration) and the [`open` wrapper](../dot_local/bin/executable_open) prevent agents from inheriting another pane's `REX_*` variables. As long as that pane exists, `rex whoami` accepts it.

[The Lua configuration](../dot_config/rex/init.lua) leaves Claude Code, Codex and OpenCode recovery to Rexume. Without its daemon, or the plugin for OpenCode, the pane returns to a shell. Before enabling Rex's Claude Code rule, make the [launcher](../dot_local/share/claude-launcher/bin/executable_claude) pass its selected route in the recorded arguments. Otherwise Rex replays the command with the saved default route.

### Hook drift

Apply restores the hook commands from this repository. They suppress Rex's errors, so a stale command can silently leave agents without pane context. The [hook check](../.chezmoiscripts/run_after_check-rex-hooks.sh) warns about hooks for detected agents unless `rex skill status` marks them current or unsupported.

The app and server update independently. [Shell startup](../dot_zshenv) prefers the pane's CLI, then the local server's, then the CLI Homebrew links from the app. Check `rex version` and `rex server status` before editing hooks. An older server can flag a newer hook as outdated. Save work before updating the server in Rex settings. Restarting it closes all sessions.

Generate fresh entries with `rex skill setup --session-naming=false` in an empty temporary HOME. Copy changed entries into the source registrations. If the entries already match, run the same command outside the sandbox in a Rex pane with your usual HOME to refresh the installed skill stubs.

## Agent guard

The [agent-guard package](https://github.com/Entwining/agent-guard), which [`Brewfile`](../Brewfile) installs from `Entwining/tap`, owns the guard rules, parser, and tests. The [Claude Code settings](../.chezmoitemplates/claude/settings.json), Codex's [`guard-bash`](../dot_codex/managed-hooks/executable_guard-bash) under [its requirements](../.chezmoitemplates/codex/requirements.toml), the adapter in the [Pi extensions package](https://github.com/Entwining/pi-extensions#extensions), and [Antigravity CLI](#antigravity-cli-configuration) all run its Homebrew binary. Use `/opt/homebrew/opt/agent-guard/bin/agent-guard` because `brew upgrade` unlinks the executable in `/opt/homebrew/bin` before installing the new version and keeps the previous version available through `opt` during installation.

Every agent must block a guarded call if the guard cannot start. Keep `onFailure` set to `"block"` on the Claude Code and Codex hooks. Keep hook timeouts above the guard's internal deadline and check the [guard's runtime requirements](https://github.com/Entwining/agent-guard/blob/main/docs/setup.md#register-claude-code) when upgrading. `guard-bash` handles a missing binary itself so the error names the install command.

Antigravity [ignores user hook execution errors](https://antigravity.google/docs/hooks/). If `PreToolUse` or `PostToolUse` fails, the [shell fallback](../.chezmoitemplates/antigravity/hooks.json) exits successfully and denies the call or withholds its output. It cannot act if the shell fails to start or the hook times out.

The command sandboxes and the guard keep an agent from damaging the machine or exposing credentials by mistake or by following instructions planted in content it reads. They do not contain an agent that deliberately works around them; that would take a separate account or machine, which this setup forgoes because agents work with the user's own signed-in CLIs, toolchains, and checkouts. Credential directories the guard does not know are listed once in [`sandbox/credential-directories.json`](../.chezmoitemplates/sandbox/credential-directories.json), which generates the guard's declaration so it denies agents' reads of them; an entry marked `allowWrite`, for a CLI that refreshes its session there, also stays writable to sandboxed commands so a rotated token is saved.

## Environment file edits

[Protected Inputs](../.chezmoitemplates/agents/protected-inputs.md) defines which edits an agent may make. Maskey owns `mk env`, its tests, and its skill. Its backups under `~/Library/Caches/io.github.entwining.maskey` contain the original values, so keep that path in the [guard's credential directories](../.chezmoitemplates/sandbox/credential-directories.json).

The [guard](#agent-guard) also names the command in refusals. Coordinate command changes across Maskey, the guard, and Protected Inputs.

## Agent browser

Agents drive web pages in Google Chrome Beta, started by [`chrome-agent`](../dot_local/bin/executable_chrome-agent) with its own profile and a DevTools port on 127.0.0.1, so connecting raises no `Allow remote debugging?` prompt that someone at the Mac would have to click. It is a separate app rather than another profile of the personal Chrome, because Chrome ignores `--remote-debugging-port` on its default data directory, a port on the personal data directory would expose every profile in it, and a second instance of `Google Chrome.app` shares the personal one's app identity. The launcher, the `chrome-agent` MCP servers, Oracle's `browser.remoteChrome`, and the [Snowflake CLI wrapper](#snowflake-cli-execution) each name that port.

Local processes, including sandboxed commands, can drive Chrome Beta and read cookies through the unauthenticated DevTools port. A random port or a token readable by those processes would offer no isolation. We accept that exposure only for [the sign-ins agents need](SETUP.md#after-installation). Keep the loopback binding and never pass `--remote-allow-origins=*`, which removes Chrome's Origin check against web pages.

Each `chrome-agent` MCP server starts Chrome Beta on demand. If the browser quits later, [run `chrome-agent` outside the sandbox](../.chezmoitemplates/agents/tools.md) to restart it for existing servers and Oracle. macOS can reopen Chrome Beta at login with its default data directory. The launcher quits only that instance and reports other instances that fail to answer on the port. If on-demand launches prove unreliable, use a LaunchAgent to keep the browser running.

Keep Chrome Beta in the background while agents work. Opening `/json/new` or calling `Target.createTarget` without `background` restores a minimized window. Use `--backgroundNewPages` on the MCP servers, `browser.noFocus` in Oracle, and background targets in the Snowflake wrapper. Snowflake can raise the window if sign-in stalls, and Oracle can do so on remote attach for a Cloudflare check or when it cannot emulate focus.

The `chrome-user` MCP servers keep `--autoConnect` to the personal Chrome for tasks that need the user's own accounts or tabs, where Chrome's per-connection Allow prompt guards those sign-ins. Claude Code and Pi render their MCP servers from [one fragment](../.chezmoitemplates/mcp/servers.json), and Codex renders its `chrome-agent` table from the same entry; Codex reaches the personal Chrome through its bundled Chrome plugin instead of `chrome-user`. Keep browser selection in the [shared tool instructions](../.chezmoitemplates/agents/tools.md). Server names alone led agents to use personal Chrome for work dashboards.

Both servers read and write local files, such as snapshots, screenshots, scripts, and uploads, only in their own temporary directory, the client's workspace, and the [allowed directories](../.chezmoitemplates/mcp/allowed-directories.json): the agents' temporary directories, where they keep scratch files (`/private/tmp` holds Claude Code's and Pi's), and `~/Code/worktrees`, where they keep long-lived worktrees. The servers run outside every command sandbox, so an allowed directory holding a credential store would let `upload_file` send a file the sandboxes deny.

## Shared agent instructions

Keep shared headings and text in [section fragments](../.chezmoitemplates/agents/). Each root includes every fragment once in the same order. Only Claude Code and Codex append runtime-specific paragraphs. Keep coding principles separate so evaluations can omit that section without changing any other bytes. Rendered evaluation documents stay outside the repository.

Pi reads the shared core through [`~/.pi/agent/AGENTS.md`](../private_dot_pi/private_agent/private_AGENTS.md.tmpl), not `APPEND_SYSTEM.md`, because a project `.pi/APPEND_SYSTEM.md` replaces the global file of that name, while global and project context files coexist.

Antigravity loads the same shared core from [`~/.gemini/AGENTS.md`](../dot_gemini/private_AGENTS.md.tmpl). Keep only one copy across its [global rule locations](https://antigravity.google/docs/rules/).

To compare a baseline with a candidate version of these instructions, [`run-trial.ts`](instruction-eval/run-trial.ts) runs one confined Claude Code or Codex trial with a given file as its global instructions; it has no Pi entry. An independent CLI upgrade can break the launch before any model turn, so run its `selftest` before each batch instead of relying on CI. Cases, grading, and run records come from real sessions and stay outside the repository.

A new model generation is a reason to check these instructions, not to rewrite them. Update the pinned IDs, then run the saved cases on the current text with each runtime's main model. Change text only for a case that fails there or a revert check that real use has met. When a change ships without a passing comparison, record its revert check with a threshold and an end date, and write the verdict, including `no change`, by that date.

Each runtime delivers [reminders](../.chezmoitemplates/agents/reminders) at the event that needs them. Add a fragment and wire its event into each adapter. After compaction, repeat the evidence reminder after the compaction reminder because the summary can drop the copy that followed the original prompt.

- [Claude Code](../dot_claude/hooks/executable_reminders.sh.tmpl) and [Codex](../dot_codex/managed-hooks/executable_reminders.tmpl) keep one copy per `UserPromptSubmit` or `SessionStart` with source `compact`. Claude Code subagents get no `UserPromptSubmit`, so `SubagentStart` supplies the evidence reminder as JSON `additionalContext`. That event ignores plain output. Codex already submits a prompt for delegated tasks.
- Codex needs the [requirements script](../.chezmoiscripts/run_onchange_after_setup-codex-requirements.sh.tmpl) to register the hook. Its prompt branch also carries the Markdown link rule. If Codex exits between compaction and the next turn, [the queued reminder can be lost](https://github.com/openai/codex/issues/56316). The hook cannot recover it on resume.
- [Pi](../private_dot_pi/private_agent/extensions/reminders.ts.tmpl) inserts reminders into requests without saving them in the session. Placing evidence after each prompt and both reminders after retained pre-compaction messages keeps each request a prefix of the next between compactions.
- [Antigravity CLI](../dot_gemini/antigravity-cli/private_hooks.ts.tmpl) sends the evidence reminder at the start of each turn and both reminders at the first `PreInvocation` after a checkpoint. Automatic compaction and `/compact <task>` can write the checkpoint after the hook runs, so the first reply can precede the reminders.

The compaction reminder applies, at the continuation boundary, the inherited-state check of the evidence reminder and the skill-loading and conversation-language rules that other shared sections own. The evidence reminder holds its rules alone, because in replays of long sessions, including cases held out from the ones it was written against, the text beside the prompt changed how agents reported problems they noticed, while the same rule in the startup instructions did not. Keep it short, since Claude Code and Codex keep a copy per prompt, and put a rule there only when the startup instructions demonstrably fail to reach its decision point.

## Snowflake CLI execution

Every agent runs Homebrew's `snow` through [`~/.local/bin/snow`](../dot_local/bin/executable_snow), a script run by Homebrew snow's own interpreter that makes the connector's token-cache factory choose its Linux file cache, `~/.cache/snowflake/credential_cache_v1.json`, so one browser sign-in serves every later `snow` process until the token expires. Until then the token sits in a file any process running as the user can read, so its directory is in the [credential-directory registry](../.chezmoitemplates/sandbox/credential-directories.json) the guard reads. The alternatives cost more: the Keychain asks again in every concurrent process after each Homebrew Python upgrade, and no cache means a browser sign-in per call.

Keep `~/.local/bin` ahead of `/opt/homebrew/bin` in [shell startup](#shell-startup) so agents use the wrapper. If a connector upgrade removes the `token_cache` module, let the import fail and choose a token store again. A silent fallback would bring back Keychain prompts.

The wrapper opens the sign-in page in a background tab of the [agent browser](#agent-browser) through its DevTools port and closes the tab when `snow` exits, so the browser's identity-provider session completes the sign-in without taking the user's focus. When that session has ended, the identity provider waits for the user, so the wrapper brings the browser to the front when a sign-in is still pending after the few seconds a silent one takes. Command sandboxes reach the port, so a sandboxed `snow` signs in while the browser runs; starting the browser is an app launch, which needs a call outside the sandbox. On Claude, `permissions.allow` and `sandbox.excludedCommands` run a direct `snow` call outside the sandbox, while a call [the exclusion does not match](../.claude/rules/claude-code-settings.md#sandbox), such as one piped or redirected, stays in it. On Codex, `snow` runs in the inner sandbox unless an approved escalation moves it out, and writes the token cache through the profile's `~/.cache` write.

When the page cannot be opened and `SNOWFLAKE_AUTH_FORCE_SERVER` is unset, the wrapper prints a hint to rerun the bare command, as the [Snowflake recovery instructions](../dot_agents/skills/ops/references/snowflake.md) direct, before the connector aborts at its prompt for a pasted redirect URL. Codex's `SNOWFLAKE_AUTH_FORCE_SERVER=true` instead keeps the connector's loopback callback waiting while the agent opens the printed URL through browser control, which needs an identity-provider session in that browser. Snowflake RBAC owns server authorization. Do not narrow the route to `snow sql -q` or restore workspace `uvx` runtimes.

## Managed skill registry

[`dot_agents/skills/<name>/SKILL.md`](../dot_agents/skills/) is the source of chezmoi-managed skills and is mirrored into `~/.agents/skills`, which Claude Code reads through the managed `~/.claude/skills` symlink, so never add a skill under `~/.claude/skills`. Resolve an installed path with `chezmoi source-path` and edit the source. Leave unmanaged installed skills out of bulk maintenance and change one only when the user names it; `~/.agents/.skill-lock.json` is runtime-owned install state. `references`, `scripts`, and `assets` stay inside their skill, and the registry has no index, manifest, or category directories.

Keep only skills this repository authors in source so an upstream guide cannot silently go stale here. For CLI workflows a local skill does not cover, have it consult the guide for the installed release. Never [install the upstream glab skill globally](https://docs.gitlab.com/cli/skills/install/), because it would write to the managed skill's path.

The [Homebrew installer](../.chezmoiscripts/run_onchange_before_install-brew-packages.sh.tmpl) links the Maskey and Sessidx skills. [`setup-rex`](../dot_local/bin/executable_setup-rex) installs stubs that load the Rex and Rexume guides from their CLIs. Rerun the corresponding installer to restore a missing entry. [`symlink_surge`](../dot_agents/skills/symlink_surge) points into Surge.app.

## Identity and encrypted data

A private value that a script needs only when it runs can come from [Maskey](#credential-backed-features) then, so a new Mac gets it without a prompt, provided the script runs after the Homebrew installer adds Maskey. A value a template renders stays a prompt: `chezmoi init` renders `.chezmoi.toml.tmpl` before Maskey is installed, and reading Maskey from templates would make every `chezmoi diff`, `status`, and `apply` depend on the Keychain.

Private GPG keys stay on the YubiKey. [Bootstrap](#bootstrap) imports only the public key.

Agents may read only the top-level SSH client config (`config`, `config.*`), public keys, `allowed_signers` and `known_hosts` under `~/.ssh`. Protect the directory so private keys need no naming convention. The [guard](#agent-guard) and [sandbox](../.chezmoitemplates/sandbox/allowed-read-paths.json) allow `known_hosts*`, which can match more files than this permission covers.

### Git identity and signing

GitHub verifies OpenPGP signatures from the YubiKey's signature key. GitLab verifies SSH signatures from the card's authentication key as registered on the GitLab account, so the work address never becomes a user ID on the personal OpenPGP key, and nothing about the employer is published with that key or has to be revoked from it later. Local Git verifies those signatures against the encrypted `~/.ssh/allowed_signers`, which GitLab never reads.

[Git configuration](../dot_config/git/config.tmpl) loads the GitHub identity by default. Either a path under `~/Code/GitLab/` or an HTTPS remote on the private GitLab selects the GitLab identity. The remote condition covers clones elsewhere, where GitLab push rules would reject the GitHub identity.

The [setup script](../.chezmoiscripts/run_onchange_after_setup-gitconfig.sh.tmpl) reads the signing key ID from `gpg --card-status` for [`github.config`](../.chezmoitemplates/git/github.config). It embeds the exported authentication key in [`gitlab.config`](../.chezmoitemplates/git/gitlab.config) using Git's `key::` form, so signing needs no key file under `~/.ssh`. It replaces `gitlab.config` only after reading both identity fields from Maskey. A failed read leaves the previous identity in place.

A [replacement signing key](SETUP.md#replace-a-signing-key) leaves both script triggers unchanged.

[`git-ssh-gpg-agent`](../dot_config/git/executable_git-ssh-gpg-agent) exists because gpg-agent serves the card's SSH key on `~/.gnupg/S.gpg-agent.ssh` while shells keep the macOS ssh-agent in `SSH_AUTH_SOCK`: it points `SSH_AUTH_SOCK` at the gpg-agent socket and runs `ssh-keygen` for GitLab's `gpg.ssh.program`. Git reaches GitHub and GitLab over HTTPS through the `gh` and `glab` credential helpers; the `IdentityAgent` entry for GitHub in [`private_config`](../private_dot_ssh/private_config) keeps `git@github.com:` URLs and bare `ssh` working, and [the shared sandbox Unix socket list](../.chezmoitemplates/sandbox/allowed-unix-sockets.json) lets sandboxed commands reach gpg-agent. Changing the socket path means updating that entry, the wrapper, and that list.

### Credential-backed features

[Maskey](https://github.com/Entwining/maskey) syncs its `icloud` store through iCloud Keychain. Only the entries below are required by this repository. Each pairs a namespace with the variable its consumer receives. The [contract test](tests/agent-instructions.test.ts) checks these names against the linked consumers.

```text
claude-gateway/ANTHROPIC_AUTH_TOKEN
claude-gateway/ANTHROPIC_VERTEX_BASE_URL
claude-gateway/ANTHROPIC_VERTEX_PROJECT_ID
context7/CONTEXT7_API_KEY
git/GITLAB_USER_EMAIL
git/GITLAB_USER_NAME
glab/GITLAB_CLIENT_ID
glab/GLAB_CONTAINER_REGISTRY_DOMAINS
npm/NPM_PRIVATE_SCOPES
pi/ANTHROPIC_API_KEY
pi/RC_GATEWAY_API_KEY
slack/SLACKCLI_TOKEN
typesafe/TYPESAFE_API_KEY
```

`mk run` gives the selected entries to the command it starts and masks each exact value in that command's output, so keep non-secret constants in the consumer: a stored `1` would mask every 1. `mk get` returns an entry's value to the caller only after the owner grants that entry program access in Maskey, after which any program that can run `mk` can read it, so grant it only to the entries the consumers below read with `mk get`. Every consumer passes `--store icloud`, because a Mac with a second Maskey store can make that one its default, and a command without `--store` then looks there.

Each namespace's consumers:

- `claude-gateway`: The [Claude launcher](../dot_local/share/claude-launcher/bin/executable_claude) reads these entries with `mk get`, only in gateway mode.
- `context7`: Every Context7 consumer goes through the [Context7 skill](../dot_agents/skills/context7/SKILL.md), which runs `ctx7` under `mk run --store icloud context7` so `CONTEXT7_API_KEY` reaches only that child process. The namespace may carry an optional `CONTEXT7_BASE_URL`, absent by default, pointing without a trailing slash at a trusted reverse proxy for the official `/api/v2` query API; add that host to the shared [sandbox allowlist](../.claude/rules/claude-code-settings.md#sandbox). Validate a Context7 change with a resolve-and-query through the skill.
- `git`: The [Git configuration script](../.chezmoiscripts/run_onchange_after_setup-gitconfig.sh.tmpl) uses `mk run` to write `GITLAB_USER_EMAIL` and `GITLAB_USER_NAME` into `gitlab.config` for the [GitLab identity](#git-identity-and-signing).
- `glab`: The [glab setup script](../.chezmoiscripts/run_onchange_after_setup-glab.sh.tmpl) writes `GITLAB_CLIENT_ID`, the private GitLab's OAuth application ID, and `GLAB_CONTAINER_REGISTRY_DOMAINS`, its comma-separated container registry domains, into glab's configuration from a command under `mk run`; the names are the variables glab itself reads.
- `npm`: The [npm registry setup script](../.chezmoiscripts/run_after_setup-npm-registry.sh.tmpl) routes each scope in the comma-separated `NPM_PRIVATE_SCOPES` to the registry from the `private.npm.registry` prompt in `~/.npmrc`, and signs in through the browser when that registry rejects the saved token. A scope dropped from the list keeps its route in `~/.npmrc` until `npm config delete <scope>:registry`.
- `pi` and `typesafe`: The [Pi model configuration](../private_dot_pi/private_agent/private_models.json.tmpl) reads `ANTHROPIC_API_KEY` and `RC_GATEWAY_API_KEY` from the `pi` namespace and `TYPESAFE_API_KEY` from the `typesafe` namespace with `mk get`.
- `slack`: [`~/.local/bin/slackcli`](../dot_local/bin/executable_slackcli.tmpl) shadows Homebrew's `slackcli` and runs it under `mk run --store icloud slack/SLACKCLI_TOKEN`, so agents and the ops skill call plain `slackcli` while one Slack user token serves both Macs. When Slack rejects the token, the wrapper issues a new one through the Slack OAuth bridge on the gateway from the `private.rcGateway.baseUrl` prompt, approving Slack's consent page in a background tab of the agents' browser, writes it to the entry, and runs the command again once. It leaves only a Slack or gateway sign-in in that browser to an agent.
