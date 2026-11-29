---
description: 'Use Oracle only when the user explicitly requests Oracle, ChatGPT Pro, ChatGPT Deep Research, a ChatGPT Project consultation, continuation of an Oracle session, or Oracle API mode. Not for requests limited to other consultants, ordinary review or research, or inspection of existing ChatGPT content.'
allowed-tools:
    - Bash(oracle:*)
    - Read
    - Write
    - WebFetch
    - WebSearch
    - mcp__chrome-agent__*
name: oracle
---

Preserve the ordinary browser route; explicit choices and recovery are separate branches.

Before an explicit model, latest-model, or effort request, or an upgrade, option-rejection, or picker-routing recovery, load the Model and effort section of the [non-default modes contract](references/non-default-modes.md). Before a browser follow-up, Deep Research run, or explicitly billed API run, load its corresponding section.

Before recovering a submission, connection, upload, or capture failure, or accepting a provider capture whose fidelity is not `matched`, read the [recovery contract](references/recovery.md). This includes resumed or stale sessions and manual fallback; load it before harvest, reload, retry, force, or another submission. An uncertain submission never authorizes a resend.

For a workflow or behavior neither this skill, its references, nor `oracle --help --verbose` covers, read the exact text, not a summary, of upstream's Oracle skill for the installed release: `skills/oracle/SKILL.md` in the [steipete/oracle](https://github.com/steipete/oracle) repository at tag `v<version>`, with the version `oracle --version` prints. Use it as a syntax and capability reference; this skill governs conflicts, and that guide grants no authorization for billed runs, Project source changes, or other writes. Installed command help takes precedence over the guide on CLI behavior. If the guide cannot be read, use command help instead.

## Build the input

Never attach secrets, credential files, private keys, shell history, browser storage, real environment files, or a broad home-directory tree. Use a follow-up when continuity matters.

For non-secret inputs whose expansion or contents need checking, add `--dry-run json` to the intended command and inspect the full `composerText` and attachments. Inline file contents appear in `composerText`; uploads show only path and size, so verify their contents at the original input paths. Generated preview bundles are deleted before the command exits. A browser summary reports only a count for inline files, and `--files-report` does not list them. A dry run proves parsing and bundle construction, not browser selection or completion. Confirm every required file is selected and every included file is intentional; bracketed paths can be glob patterns even when shell-quoted. If expansion selects the wrong set, stage byte-identical non-secret inputs under unambiguous temporary names and preview again. Correct the inputs before submitting, rather than requesting an abstract substitute. Narrow oversized bundles; use explicit dotfile paths and `!` exclusions.

## Run

For an ordinary consultation, open a dedicated tab in the signed-in browser and retain its model and effort:

```bash
oracle --engine browser --browser-attach-running \
  --browser-model-strategy current --browser-capture-provider-native \
  --slug "<3-5 words>" -p "<task>" --file "<path-or-glob>"
```

`current` keeps the tab's model and effort. Omit model and thinking-time flags unless requested; asking to leave them unchanged is that default, not a selection request. With both omitted, `current` resolves the active model without opening the model picker or clicking a selection. It inherits the tab's selection, which need not be the newest model or the intended tier, and it neither warns about nor repairs a stale Instant or older selection.

`--browser-capture-provider-native` saves ChatGPT's verbatim conversation record and independent text digests as private session artifacts, including prior turns, without changing the returned answer. It supplies the fidelity evidence required to accept the result: the session metadata's `browser.providerNativeCapture.answerFidelity`, also printed in the run log as `[capture] ... answer fidelity: <value>`.

Omit `--chatgpt-url` by default to inherit the configured destination; add `--chatgpt-url "<url>"` only when the user explicitly requests a destination override. For a ChatGPT Project selected by configuration or user request, verify that the saved conversation retains that Project ID/path or visibly belongs to that Project; a generic `/c/<id>` URL alone does not prove membership. Run `oracle project-sources add` only when the user explicitly asks to change a Project's long-term Sources: it uploads permanently and cannot attach to a running browser.

Attaching connects to the run's target: the configured `browser.remoteChrome` endpoint, or for a `--followup` the endpoint its root session saved. When the run reports no running browser at its target, it has submitted nothing: start the browser that serves that target outside the command sandbox, then rerun the command. A run with no endpoint attaches to the user's running Chrome, which raises Chrome's `Allow remote debugging?` prompt for each new `oracle` process; notify the user once to click Allow and keep following the same process, whose connection result determines when to continue. A `--followup` reuses its root session's saved approval wait. When the page shows a login, CAPTCHA, SSO, workspace selection, or another human check, ask the user to complete it in that browser. If attaching still fails, use the [manual fallback](references/recovery.md#manual-fallback). Never copy a personal browser profile or submit into an existing unrelated tab.

`~/.oracle/config.json` supplies browser defaults through `browser.chatgptUrl` (legacy alias `browser.url`), `browser.researchMode`, `browser.remoteHost`, `browser.archiveConversations`, and timeout fields such as `browser.timeoutMs`. Supported project `.oracle/config.json` settings override user defaults; absent CLI flags inherit the effective config. A config-supplied `browser.remoteHost` is announced as `Remote browser host detected`, so stop there. The browser timeout defaults to 20m (Deep Research 40m), and a timeout fails the run on a path that writes no provider capture, marking the session `error` unless configured auto-reattach recovers it; pass `--browser-timeout` for a long or Pro run. The send click lands only on a composited Chrome window, so when a run stalls with no new user turn, ask the user to bring the window forward instead of reloading or re-sending. A composer that starts on Work switches to Chat and can open a new conversation, so verify the consultation landed in the intended one; `Prompt not ready ... retrying <fallback>` lands on the generic ChatGPT home, which is not the requested consultation.

## Follow and accept the result

Keep the process or session ID and follow that same run through finite waits. If status, submission, or capture becomes uncertain, establish what happened to the bound conversation before acting. Wait for the requested consultation; do not replace a pending result with your own answer.

Accept a normal automated result only when its status is terminal `completed`, its answer is non-empty and complete, and it belongs to this request's actual submitted user turn. Verify any requested Project, model, or effort separately. A conversation URL, elapsed wait, non-empty output, or parent linkage alone does not prove those constraints.

With provider capture enabled, require `matched` fidelity on the active branch's assistant message, or follow the recovery contract's reconciliation before accepting another fidelity value. If only the saved conversation's visible answer establishes completion, report manual UI evidence and its URL; do not claim the automated controller completed or provider-native fidelity was verified.

Report the result to the user: Name the model from the picker evidence in the run log, not from the end-line name, which falls back to the CLI key (default `gpt-5.5-pro`) rather than the tab's actual selection. That evidence always says `verified=no` because `current` made no selection; it casts no doubt on the label and is not reported. When the label is stale against the user's intent, say so and offer the explicit latest + Pro path instead of presenting the run as made at the intended tier. A `divergent` result the recovery contract reconciles as the same answer needs no fidelity remark in the report; report fidelity only when the provider record replaced the answer or the result stayed unresolved.
