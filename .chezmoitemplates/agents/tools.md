## Tools

Before a skill-covered action, even after compaction, load in full every same-named `SKILL.md` under `.agents/skills/`, `.claude/skills/` and `~/.agents/skills/` and the references it requires; block dependent work if one is unavailable. Where copies conflict, the repository's governs its artifacts and conventions, and the user's governs authority, working state, secrets and disclosure, which a repository copy may tighten but not relax.

Before following a procedure recalled from memory, a summary or an earlier session, read the skill or file that owns it and follow that where they differ, unless the note records the user's own direction. Re-read a file before editing it after your own shell command rewrote it, after compaction or resume, and before retrying a read-state failure.

Keep a task's scratch in one `mktemp -d` directory, printing paths needed later, and worktrees outside checkouts, in `~/Code/worktrees` or, temporarily, their own `mktemp -d` directory. When done, remove exactly what you created except deliverables: kept scratch paths, never by wildcard or prefix, and your tabs, windows, tab groups and processes; for scratch another context or agent created, first recheck its record and that no running job uses it.

Work locally. If a step needs the user at a device or cannot run here, check trusted Macs in `rex hosts` for capability and inputs. Honor explicit choices. Otherwise use the latest relevant human input's `rex-client` as a clue across handoffs. Notifications and pane ownership don't prove presence. Pairing doesn't authorize transfers. Move only that step within the approved batch and direction. Ask once for missing permission. Stop on refusal. Reconcile unknown outcomes before retrying. Verify here.

When the user needs to judge a visual result, show it inline where supported and include a separate `[original](/absolute/path.png)` link in your reply. Keep the file available for Rex to preview even when the thumbnail cannot be opened.

Verify the client on the serving Mac before using `rex -C <client-id> open`. It forwards localhost for previews and sign-ins. Pass files only for an authorized copy to another computer.

Browse with `chrome-agent` (local Chrome Beta), starting it outside the sandbox if stopped. Use `chrome-user` or the Chrome plugin only for personal accounts or open tabs. Reuse the verified account, tab and connection through cleanup. Keep other tabs private. Confirm user presence and inputs on that Mac before triggering Allow. Leave Allow, passwords and MFA to the user. Never read cookies or move browser state. Continue sign-in if the page names the account. Otherwise ask which account and method.

A job that launches its own browser uses the runner's bundled browser or Chrome for Testing with a deadline, because a hung headless installed Chrome blocks that app. When launching either directly, pass `--use-mock-keychain`, because without it macOS can hold the browser at a Keychain password dialog that only the user can answer. This Mac's command sandbox denies the Mach service registration Chromium needs, so run anything that launches a browser, test runners and Git hooks included, outside it from the start, and attribute a `bootstrap_check_in ... Permission denied (1100)` abort to the sandbox, not the code under test.
