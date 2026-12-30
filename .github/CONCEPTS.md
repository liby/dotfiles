# Repository concepts

## Bootstrap

Scripts in [`.chezmoiscripts/`](../.chezmoiscripts/) have no ordering prefixes. When one depends on another in the same phase, make it check for what it needs before it writes anything. A targeted apply runs only the scripts you name, in target-path order, and runs even `after` scripts before the files named in the same call, so apply a script's input files in a separate call first.

Any change to the rendered text of a `run_once` or `run_onchange` script can rerun it, including a comment or an embedded input. Some of these scripts need `sudo`, the YubiKey, or a browser, so hold a comment-only edit until a change that needs the rerun anyway. Editing `.lib/step.zsh` reruns nothing.

A gpg-agent or keyboxd started by a sandboxed program inherits its sandbox and cannot reach the card, so `no-autostart` in `~/.gnupg/common.conf` leaves starting them to launchd. GPG setup runs in the `before` phase because chezmoi needs the card to decrypt files.

## Package and tool ownership

Coding agents and service CLIs track current releases. The development tools in [`.github/dev-tools`](dev-tools/) are pinned, and Renovate updates them after a release-age window. proto and rustup runtimes are unpinned and have no window.

Keep proto's shims ahead of Homebrew on PATH so a CLI's Node.js dependency cannot override a project's choice. Never run `proto upgrade`: its copy under `$PROTO_HOME/bin` shadows the Homebrew `proto`.

The unattended job runs its own [helper](../private_Library/private_Application%20Support/com.liby.unattended-upgrades/executable_unattended-upgrades) because Login Items shows the executable's name. Editing the helper or its plist reloads the job, which starts an upgrade at once.

Keep the dev-tools installer one script, and never let it remove tools that a Mac installed on its own.

npm, uv, pnpm, Bun, and Cargo share one release-age window. Change all of them and [Renovate](renovate.json) together, because a shorter Renovate window pins versions the installer then rejects. When a project needs a newer version, override the window for that command only. The installer also writes npm's window into `~/.npmrc`, because some npm processes never inherit `.zshenv`.

Keep rustup's default toolchain on stable and pin a dated nightly in the project that needs one: the background job would update an undated nightly every day and invalidate mbx's cached outputs. Keep Cargo's default target location so [mbx manages the outputs](https://mr-boxington.jdx.dev/managed-targets). If you move mbx's cache directory, migrate the old store explicitly, or it is never cleaned up.

Test [the Rime patches](../private_Library/Rime) in a temporary user data directory holding copies of the schemas, dictionaries, Lua modules, OpenCC data, models, and patches, with Squirrel's bundled `Contents/SharedSupport` as the shared data directory. Using `~/Library/Rime` for either can trigger LevelDB repair on the personal dictionary that Squirrel has open. After deployment, let macOS start Squirrel on demand and verify that the candidate panel appears and closes on selection. Launching with `open -j` can hide the panel even while conversion works, and `--reload` leaves it hidden.

## Repository validation

Add a check only for a realistic mistake that would otherwise surface after merge and apply or go unnoticed. Derive the expected result from the source that owns it, because a test that copies current values or wording fails on harmless edits.

Keep a behavior test beside the source it tests. [`.github/tests`](tests/) holds only tests with no managed source to sit beside. List every input that can change a slow or macOS-only check in [`ci.ts`](ci.ts). Repository validation runs only on pull requests because `main` requires an up-to-date, passing PR and allows only squash and rebase merges with no bypass. Revisit the triggers and diff selection before relaxing those rules or enabling a merge queue.

These stay outside CI on purpose: prose, full template rendering, whether a runtime enforces its permission settings, and anything that needs the Keychain, the YubiKey, a sign-in, or a fresh Mac. When you edit a skill, check its commands against the installed CLI.

Reference actions by version tag, not digest, because [`actions.lock`](workflows/actions.lock) binds tags to commits. Run `gh actions-lock` after adding a workflow or changing a `uses`.

## Configuration ownership

Applications write their own state into the files that [`modify_` sources](https://www.chezmoi.io/reference/target-types/#modify-file) manage. Replace a subtree whole when only source should write to it, so that removed fields disappear. Overlay one that the application also writes. An overlay keeps fields that source no longer declares, so after removing a declaration, [clean up the live value on each Mac](SETUP.md#update-an-existing-mac).

Manage portable preferences, including interaction habits. Do not declare a value that matches the application's default unless it enforces a boundary or the application has been seen to change it.

Export local changes before importing [`input-source-pro/settings.json`](../.chezmoitemplates/input-source-pro/settings.json). The import URL replaces rules, keyboard configurations and shortcuts without confirmation, but can leave preferences omitted from the export unchanged. The macOS defaults script writes whole arrays, so it removes a Dock tile, stack, or input source added by hand.

### Shell startup

Put exports that agents and chezmoi scripts need, and toolchain directories that must precede Homebrew, in [`~/.zshenv`](../dot_zshenv), the only user startup file that a non-login, non-interactive zsh reads. [`~/.zprofile`](../dot_zprofile) restores that order after macOS's `path_helper` changes it.

Claude Code and Pi run Homebrew bash because zsh silently broke commands that models write for bash. That bash reads no zsh startup file and inherits the environment of the zsh that launched the agent. Do not run `proto activate` in that zsh: the agent would inherit a PATH fixed to the launching project's tool versions and keep it after changing directories, while the shims pick the version for each directory.

### Codex configuration

Put a registered Desktop preference under `[desktop]` in [`config.toml`](../.chezmoitemplates/codex/config.toml). [`global-state.json`](../.chezmoitemplates/codex/global-state.json) is only for saved state that has no registered setting. Its keys are Desktop internals, so check the installed app before changing them. Apply it only while Desktop is stopped, because Desktop overwrites the file from memory.

Desktop's saved agent mode can [override the approval settings in `config.toml`](https://github.com/openai/codex/issues/33552), so [`requirements.toml`](../.chezmoitemplates/codex/requirements.toml) pins them, which also removes Full Access. Restart Desktop after changing it. Its script needs `sudo`, so apply it from an interactive terminal.

The `development` profile makes `.git/config` and `.git/hooks` read-only in the workspace. A linked worktree uses those in the main checkout's Git directory, which stay unprotected wherever the profile makes that directory writable.

With `secret_auth_storage` enabled, Codex stores the sign-in and MCP OAuth tokens in encrypted files under `~/.codex/secrets` and keeps the key in the Keychain. Switching from direct Keychain storage does not migrate credentials. Since `codex login status` checks only the selected store, run `codex -c 'cli_auth_credentials_store="keyring"' -c features.secret_auth_storage=true login status` before applying on another Mac. Check MCP OAuth separately. Agents never migrate, rewrite, or delete the store.

Even with `daemon_auto_start` off, a new TUI attaches to a shared app-server daemon that is already running, and its hooks and commands then see the `REX_*` values of the pane that started the daemon. Stopping the daemon takes its TUIs offline. To retire one, wait until none of its sessions is working, quit each TUI and keep the `codex resume <id>` it prints, run `codex app-server daemon stop`, and resume each session in the pane it came from.

### GitLab CLI configuration

glab keeps its tokens in plaintext in `config.yml` on purpose: Codex's sandbox blocks the shared-memory write a Keychain update needs, and glab refuses to refresh a token it cannot save. The Keychain would not limit agents either, because they can use the tokens through glab. After `invalid_grant`, use the [setup script's](../.chezmoiscripts/run_onchange_after_setup-glab.sh.tmpl) login command, because bare `glab auth login` moves the tokens back to the Keychain. [Rerun the script](SETUP.md#rerun-a-setup-script) after changing the `glab` entries in Maskey, because its trigger does not see them.

### Pi configuration

To keep the Macs alike, every apply overwrites the startup and per-model thinking defaults saved in Pi's UI and changes that `/mcp` saved to a declared server. After applying settings, run `/reload` and select the model again. A changed `enabledModels` needs a new session.

Never adopt `~/.pi/agent` wholesale: it holds credentials, sessions, and trust decisions. Keep both managed source directories `private_`.

### Antigravity CLI configuration

The model and trusted folders are left to each Mac. The settings modifier replaces whole top-level keys, so anything `agy` saved under `permissions` is lost on apply. The desktop app and IDE share `~/.gemini/config/hooks.json`, so the [CLI adapter](../dot_gemini/antigravity-cli/private_hooks.ts) skips their transcripts.

## Rex integration

Rex owns its agent hooks. The app and server update themselves but leave the installed hooks and skills as they were, and an outdated hook silently leaves agents without pane context, because its command hides errors. The unattended job therefore reruns `rex skill setup`. [Claude's settings](../.chezmoitemplates/claude/settings.json) and [Codex's hooks](../.chezmoitemplates/codex/hooks.json) leave Rex's entries out, and apply [carries the live ones over](../.chezmoitemplates/agents/merge-rex-hooks.tmpl). Codex asks for trust again after a hook changes or moves.

Keep the Rexume hook commands exactly as its installer generates them, or the installer stops recognizing them.

Only the agent that coordinates a shared session names it. Session naming therefore stays off, which is Rex's default on a first setup. A later setup keeps each agent's choice.

Turning off **Integrate with available agents** in Rex does not last, because the unattended job installs the hooks again. Remove that step too. Remote Control stays on because theme import and agent actions need it.

`superlogical`, Rex's community MCP server, is declared only in the projects that use it, so other projects neither load its tools nor ask for its sign-in. Change `.mcp.json`, `.codex/config.toml`, and `.pi/mcp.json` together.

## Agent guard

The guard and the sandboxes limit mistakes and prompt injection. They cannot contain an agent that deliberately works around them.

The rules, parser, and tests live in the [agent-guard repository](https://github.com/Entwining/agent-guard). Call `/opt/homebrew/opt/agent-guard/bin/agent-guard`, never the link in `/opt/homebrew/bin`, which `brew upgrade` removes before it installs the new version.

Every agent must block a guarded call when the guard cannot run. Keep hook timeouts above the guard's internal deadline. Antigravity ignores hook execution errors, so its [shell fallback](../.chezmoitemplates/antigravity/hooks.json) denies the call, but it cannot act if the shell fails to start or the hook times out.

Declare a credential directory the guard does not know in [`credential-directories.json`](../.chezmoitemplates/sandbox/credential-directories.json). Set `allowWrite` only for a CLI that saves a refreshed session there: a sandboxed refresh that rotates the token but cannot save it loses the session. Sandboxed commands can still read the directory, so only the guard refuses those reads.

## Environment file edits

The backups that `mk env` keeps in `~/Library/Caches/io.github.entwining.maskey` hold the original values, so keep that path in [`credential-directories.json`](../.chezmoitemplates/sandbox/credential-directories.json). The guard's refusals also name the command, so a change to it must reach Maskey, the guard, and [Protected Inputs](../.chezmoitemplates/agents/protected-inputs.md) together.

## Agent browser

Agents use Google Chrome Beta with its own profile and a DevTools port, so connecting raises no prompt that someone at the Mac would have to click. The personal Chrome cannot do this: Chrome ignores `--remote-debugging-port` on its default data directory, and a second instance of `Google Chrome.app` shares the personal one's app identity.

Any local process, sandboxed commands included, can drive Chrome Beta and read its cookies through that port. We accept that only for [the sign-ins agents need](SETUP.md#checklist). Keep the port bound to loopback and never pass `--remote-allow-origins=*`, which removes Chrome's Origin check against web pages.

Open tabs with `Target.createTarget` and `background: true`. `/json/new` or a foreground target restores the minimized window over the user's work.

Codex reaches the personal Chrome through its bundled plugin, which needs no Allow click. In the CLI the plugin's own `cua_repl` server fails with [`The browser access host is unavailable`](https://github.com/openai/codex/issues/56928), so [Codex's instructions](../dot_codex/AGENTS.md.tmpl) send it through `node_repl`. Remove that paragraph once `cua_repl` works in the CLI. Do not register the `chrome-user` MCP server in Codex, because Chrome asks for Allow again for every new server process.

Keep the rule for choosing a browser in the [shared tool instructions](../.chezmoitemplates/agents/tools.md), because agents do not infer it from the server names.

## Shared agent instructions

Pi reads the shared core from `~/.pi/agent/AGENTS.md` because a project's `.pi/APPEND_SYSTEM.md` replaces a global one. Antigravity reads several [global rule locations](https://antigravity.google/docs/rules/); keep the core in only one.

Only Claude Code loads `~/.claude/rules/`. The other roots copy the private rules that matter to every agent, which model routes may be billed and the term list, from there through [`private-rules.tmpl`](../.chezmoitemplates/agents/private-rules.tmpl). These files stay out of this public repository, so a change to one needs the same edit and an apply on each Mac.

[`compare.ts`](instruction-eval/compare.ts) runs private cases on this checkout and an earlier revision. Stand-ins answer for `gh`, `glab` and `sentry`, and a case can start right after a compaction; 50 cases take about six minutes with two runs each. Run it before merging a change to these instructions or to a skill, and with `--base none` when a new model becomes the main one, to find text it no longer needs. [What a result decides](../dot_agents/skills/write-skill/references/evaluation.md#what-a-result-decides) tells when to ship. It covers Claude Code only. Codex loads the `AGENTS.md` of its home beside any test copy, so testing a deletion there needs a separate signed-in `CODEX_HOME`; until one exists, watch deletions in real use. Cases, rendered documents, and run records stay outside this public repository.

Wire each new [reminder](../.chezmoitemplates/agents/reminders) into every runtime's adapter. Claude Code and Codex keep a copy for every prompt, so keep it short, and add a rule only when the startup instructions have been shown not to work for it.

If Codex exits between compaction and the next turn, [the queued reminder can be lost](https://github.com/openai/codex/issues/56316) and does not return on resume. In Antigravity, compaction can write its checkpoint after the hook runs, so the first reply can come before the reminders.

## Snowflake CLI execution

The [`snow` wrapper](../dot_local/bin/executable_snow) caches its token in `~/.cache/snowflake`, readable by any process of the user, so keep that directory in [`credential-directories.json`](../.chezmoitemplates/sandbox/credential-directories.json).

A sandboxed call can open the sign-in page only while the agent browser is running, because it cannot start an app. Keep every `snow` command usable by agents, not only `snow sql -q`, and do not restore workspace `uvx` runtimes.

## Managed skill registry

Edit skills in [`dot_agents/skills/`](../dot_agents/skills/). `~/.claude/skills` is a symlink to their installed directory, so never add one there. Leave installed skills that source does not manage out of bulk maintenance, and change one only when the user names it. `~/.agents/.skill-lock.json` is runtime-owned.

Keep only skills authored here in source, so a copied upstream guide cannot go stale unnoticed. For the rest, have a local skill consult the guide the installed CLI ships. Never [install the upstream glab skill globally](https://docs.gitlab.com/cli/skills/install/), because it writes to the managed skill's path.

## Identity and encrypted data

A value a script needs only when it runs can come from [Maskey](#credential-backed-features), if the script runs after the Homebrew installer. A value a template renders stays a prompt: `chezmoi init` renders before Maskey is installed, and reading Maskey from templates would make every `chezmoi diff`, `status`, and `apply` depend on the Keychain.

Under `~/.ssh`, agents may read only `config`, `config.*`, public keys, `allowed_signers`, and `known_hosts`. The guard and the [sandbox](../.chezmoitemplates/sandbox/allowed-read-paths.json) allow `known_hosts*`, which matches more than this permits.

### Git identity and signing

Commits are unsigned by default. Merging rewrites a branch's commits without their signatures, and agents write the commits, so a signature would only show that a card was plugged in. Tags stay signed.

GitHub verifies OpenPGP signatures from the YubiKey's signature key. GitLab verifies SSH signatures from its authentication key, so the work address never becomes a user ID on the personal OpenPGP key, where it would be published and need revoking later.

Git normally uses HTTPS for both forges through `gh` and `glab`; GitHub SSH URLs use the YubiKey. The gpg-agent SSH socket path appears in [`git-ssh-gpg-agent`](../dot_config/git/executable_git-ssh-gpg-agent), [`private_config`](../private_dot_ssh/private_config), and the [shared socket list](../.chezmoitemplates/sandbox/allowed-unix-sockets.json); change them together.

### Credential-backed features

These are the [Maskey](https://github.com/Entwining/maskey) entries this repository needs, as namespace and variable.

```text
claude-gateway/ANTHROPIC_AUTH_TOKEN
claude-gateway/ANTHROPIC_VERTEX_BASE_URL
claude-gateway/ANTHROPIC_VERTEX_PROJECT_ID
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

`mk run` masks every stored value in the command's output, so keep non-secret constants in the consumer. `mk get` needs the owner's grant, after which any program that can run `mk` can read the entry, so grant only the entries that a consumer below reads that way. Every consumer passes `--store icloud`, because another store can be a Mac's default.

- `claude-gateway`: the [Claude launcher](../dot_local/share/claude-launcher/bin/executable_claude) reads these with `mk get`, only in gateway mode.
- `git`: the [Git configuration script](../.chezmoiscripts/run_onchange_after_setup-gitconfig.sh.tmpl).
- `glab`: the [glab setup script](../.chezmoiscripts/run_onchange_after_setup-glab.sh.tmpl). `GITLAB_CLIENT_ID` is the private GitLab's OAuth application ID, and the registry domains are comma-separated.
- `npm`: the [npm registry setup script](../.chezmoiscripts/run_after_setup-npm-registry.sh.tmpl). Scopes are comma-separated. A dropped scope keeps its route until `npm config delete <scope>:registry`.
- `pi` and `typesafe`: the [Pi model configuration](../private_dot_pi/private_agent/private_models.json.tmpl) reads these with `mk get`.
- `slack`: the [`slackcli` wrapper](../dot_local/bin/executable_slackcli.tmpl).
