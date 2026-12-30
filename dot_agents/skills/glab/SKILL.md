---
name: glab
description: 'Run the GitLab CLI (`glab`) for any GitLab read or write: merge requests with their diffs, discussions, and descriptions, issues, pipelines and job logs, users, repository files, and `glab api` calls; creating or updating MRs and issues, commenting, pending review comments, approving, and merging. Load it before the first `glab` command of a task, also when GitLab is one step inside other work, such as fetching an MR during a code review, checking a pipeline while debugging, or updating an MR after a push, and when a request gives a GitLab URL or mentions `glab`. It records host routing, flag, and silent-failure traps that `glab` help does not show. Not for GitHub or local-only Git work.'
allowed-tools:
  - Bash(glab:*)
  - Bash(git:*)
  - Bash(jq:*)
  - Read
---

Use `glab` for GitLab reads and writes.

## Before a call

Do not run `glab auth status` unless a `glab` command fails with an auth or host error. Report the failing host.

`glab` sends each request, a `-R group/project` shorthand included, to the GitLab host resolved from the current checkout; outside a checkout it uses the configured default or `gitlab.com`. A config-file `host` prefers a matching remote but falls back to another recognized GitLab remote when none matches. An environment override such as `GITLAB_HOST` wins; a command that needs the checkout's project fails if no remote matches that host. For a project on another host or outside that checkout, pass `-R` with the full project URL to every command, `glab api` included, where the URL also fills `:id` and `:fullpath`; use `glab api --hostname` only for endpoints without a project. A request that reaches the wrong host need not name it: it answers 401, 403, or 404, or returns an unrelated project with the same path there. `glab config get host` prints the configured or environment default, not necessarily the host resolved from the checkout.

Check an unfamiliar flag in that subcommand's help filtered to the flag, such as `glab mr merge --help | rg -- --sha`; whole help pages are large.

For a workflow or behavior neither this skill nor the relevant subcommand's filtered help covers, `glab skills get glab` prints the guide bundled with the installed CLI. Use it as a syntax and capability reference; this skill governs conflicts, and the guide grants no authorization for pushes or other writes. Installed command help takes precedence over the guide on CLI behavior. If `glab skills get glab` fails, use command help instead.

- On versions that list `--jq` in `glab api --help`, the flag requires `--output json` (the default) and filters each page separately. Error and non-JSON responses pass through unfiltered. On an HTTP error, `glab api` prints the error body to stdout and exits non-zero, so start the same shell command with `set -o pipefail;` before piping it into `jq`; otherwise the pipeline takes `jq`'s exit status and the error can come out as `null` with exit 0. Keep `2>&1` out of that pipe, because glab's stderr then reaches `jq` as unparseable input, and do not cut the stream short with `head`: closing the pipe early kills glab with SIGPIPE, and pipefail reports the correct output as exit 141. Save the output to a file first when you need only part of it. Other commands print JSON with `-F json`, not `--json`, and accept `--jq` only together with `-F json`, and only where their help lists `-F --output`.
- Quote every `glab api` path that contains `?`, `[`, or `*`; zsh otherwise aborts with `no matches found`.
- `glab mr list` has no `--state`; it lists open MRs by default and takes `--all`, `--merged`, or `--closed`.
- `glab api` paths take the placeholders its help lists, such as `:fullpath` for the current project. Put any other value that contains `/`, such as a ref or file path, in the path as `:<name>` with `--placeholder <name>=<value>`, which encodes it as one segment; a hand-written literal needs `%2F`.
- `glab api -F` reads a value that starts with `@` as a file's contents and parses one that starts with `[` or `{` as JSON, so send literal text, such as a body that starts with `@user`, with `-f`. For multipart file uploads, use `--form 'file=@<path>'`; it cannot be combined with `-F`, `-f`, or `--input`. Without `-X`, any field makes the request a `POST`; `-X GET` sends fields as query parameters. In a JSON body, bracketed field names such as `position[new_line]` are rejected; pass the object as JSON (`-F 'position={...}'`).
- `glab ci view` is an interactive TUI, and `glab ci trace` without a job argument opens a picker and on a running job streams until the job ends.
- `glab ci retry` takes a job ID or name, not a pipeline ID; retry a whole pipeline with `glab api -X POST projects/:id/pipelines/<id>/retry`.
- In `glab mr note resolve`, `reopen`, `update`, `delete`, `draft update`, and `draft delete`, the MR comes first and the discussion or note ID last, although their usage lines show the reverse.

## Read

Answer from the complete relevant set. Save context by selecting fields and filtering noise, not by sampling: raw API objects carry users, links, and metadata the question rarely needs, while TSV, JSON lines, and plain text of the same selected fields differ by a few percent. Use `@tsv` for short single-line fields and JSON lines or plain text for long bodies.

- Facts and lists: one call with `-F json --jq`, or `glab api` piped into `jq`.
- A file in a repository: `glab api 'projects/:fullpath/repository/files/:path/raw?ref=<ref>' --placeholder path=<file-path>` returns the file text.
- MRs by text, such as a ticket key or feature name: `glab api -X GET search -f scope=merge_requests -f 'search=<text>' --paginate --output ndjson`, or `groups/<id>/search` or `projects/:fullpath/search` when you know where to look. It ranks word matches and also returns MRs whose comments match, so check where each hit matched before treating a mention as the implementation. The MR list's `search` filter matches substrings and is fast inside one project or group, but parallel `merge_requests?scope=all&search=` requests across the instance have timed out and slowed the host for everyone; search one item at a time, because the search API is rate-limited per user.
- Discussion: `glab mr view --comments` hides system activity unless `--system-logs` is passed. Read a whole MR conversation through the `discussions` API with `--paginate`: it keeps each thread with its notes' `resolvable`, `resolved`, and diff `position`, while the `notes` endpoint flattens threads. Read every human note, count skipped system notes, and when the conversation is too large for one read, save it once and read it in order in chunks, reporting how many notes were read. Notes carry no emoji reactions; when an acknowledgement matters, read `projects/:fullpath/merge_requests/<iid>/notes/<note_id>/award_emoji` with `--paginate` for the notes in question. For open review feedback only:

  ```bash
  set -o pipefail; glab api projects/:fullpath/merge_requests/<iid>/discussions --paginate --output ndjson | jq -c '
    select(any(.notes[]; .resolvable and (.resolved | not)))
    | {path: (.notes[0].position.new_path // "general"), line: (.notes[0].position | .new_line // .old_line),
       notes: [.notes[] | {author: .author.username, body}]}'
  ```

- Diff: list changed paths first with `set -o pipefail; glab api 'projects/:id/merge_requests/<iid>/diffs' --paginate --output ndjson | jq -c '{new_path, generated_file, collapsed, too_large}'`, then read `glab mr diff --raw` without lockfiles, generated, and vendored files. Both endpoints return limited results for an MR past GitLab's diff limits; read a path marked `collapsed` or `too_large` from local Git at the MR's `diff_refs`.
- CI: `glab ci get --merge-request <iid> --status failed --with-job-details -F json` names the failed jobs of the MR's head pipeline, looked up in the target project. When `head_pipeline.project_id` from `glab mr view <iid> -F json` names another project, as for a fork MR whose pipeline ran in the fork, `ci get` gets 404: query that project's pipeline, jobs, and traces. It lists runner jobs only: when the pipeline failed and no listed job without `allow_failure` did, read `projects/:id/pipelines/<id>/bridges` and repeat on each failed `downstream_pipeline.id`. Read a finished job's log with `glab api projects/:fullpath/jobs/<job-id>/trace`, with the numeric project ID in place of `:fullpath` for a pipeline in another project, and search it for the error rather than reading it whole.
- Wait for an MR's pipeline with one blocking command instead of polling the pipeline status. An external review can keep it `running` indefinitely. If the project instructions specify a read-only wait command, use it and its exit codes. Otherwise run `scripts/ci-wait <MR URL>` from this skill's directory.
  - In Claude Code, run the chosen command in the background except in an agent-team teammate, which a background completion does not wake after its turn ends. As a teammate, prefix the command with `timeout 540`, run it in the foreground with the Bash call's longest timeout and repeat if the outer timeout expires (124).
  - `ci-wait` exits 0 on success, 1 on failure, cancellation or skip, and 124 after `--timeout` (default 45m).
  - On `ci-wait` exit 2, inspect the printed description and URL instead of looping. With either wait command, a running or pending check may still be processing.
  - When a visual report is ready, open it from the check or MR comment. A shared check can link to another MR and a comment can omit images. For the full index, match the suite in the trusted bot's raw MR note (`vrt-report` on the first line). With `glab api`, append only a `vrt-data` path of the form `/uploads/<secret>/changes.json` to the MR project's `projects/:id`. Verify the project, MR, suite and capture revision (use the MR's head pipeline for merged results). For each side, match `storyId` locally to `id` in the `vrt/manifest.json` artifacts from its `jobIds` and fetch `vrt/<file>` from the matching job. If the index or any required image is unavailable, use the full review page. Inspect both images for every change (the existing side for additions and removals). Explain each change against the request and MR diff. Flag anything you couldn't inspect.
  - Fix clear regressions within scope and check the new report. [Authorization](#write-operations) to accept visual changes does not authorize merging, or vice versa. Reuse prior permission while it still applies. The index includes accepted changes and a rerun can change what a bulk action covers. Immediately before accepting, refresh the report's pending list and verify the action covers only expected changes you inspected and have permission to accept. Verify the result afterward.
  - Report blocking manual jobs, reviews and unresolved checks with their links. Ask once, with the relevant evidence and your recommendation, only for a material decision you cannot resolve or authorization you still need.
- Repeated questions over the same data: fetch once into the task's temporary directory and query that file instead of calling the API again.

## Merge Requests

At the first inspection of an existing MR, record its `web_url` and `sha` with the evidence. A review or inspection from another workflow can serve as a later approval or merge baseline only when it carries that exact URL and SHA.

A GitLab draft MR is visible to the project, and creating it can run pipelines. The `draft` label does not make MR creation an unpublished staging step; when the user authorized only draft text, keep it in chat.

An MR created with `mr create` or `glab api -X POST projects/:id/merge_requests` has no assignee unless one is passed, so unless the request names other assignees, assign the authenticated user from `glab api user`: its `username` for `--assignee`, or its `id` for `assignee_ids`.

An MR title and description describe the complete change against the target branch. Resolve the MR's URL, head SHA, and target branch with `glab mr view <id> -F json`; without an MR, take the base from the user, the target branch, or the repository default branch, never an assumed `master`. Read `git log <base>..HEAD`, the complete `git diff <base>...HEAD`, and the repository's MR template under `.gitlab/merge_request_templates/` when one exists. Without authorization for `glab mr create` or `glab mr update` on that target, return the title and description in chat; after a write, return the MR URL instead of them.

When the user asked to update the MR, pass the title and description through quoted heredocs. Choose for each payload a delimiter of letters, digits, and underscores that does not occur as a complete line in that payload:

```bash
IFS= read -r MR_TITLE <<'MR_TITLE_END_7Q4'
<title>
MR_TITLE_END_7Q4
glab mr update <iid> --title "$MR_TITLE" --description-file - --yes <<'MR_DESCRIPTION_END_7Q4'
<description>
MR_DESCRIPTION_END_7Q4
```

On `mr create`, `mr update`, `issue create`, and `issue update`, `--description -` opens an editor; `--description-file -` reads stdin.

## Comments

Pass the comment body to `glab mr note create <iid>` or `glab issue note <iid>` on stdin with a quoted heredoc, using the delimiter rule above. On older versions where `glab issue note --help` only offers an editor without `--message`, pass the body with `--message`.

Refer to an issue, MR, or epic outside the text's own project by its full URL: short references such as `#123` and `!456` resolve against the project the text lives in.

Answer inside an existing MR thread with `glab mr note create <iid> --reply <discussion-id>`, which also accepts a unique prefix of at least 8 characters, instead of opening a new discussion. Issue threads have no reply flag: POST the body to `projects/:id/issues/<iid>/discussions/<discussion-id>/notes` with `-F body=@<file>`. After an uncertain result from a top-level MR comment, `glab mr note create --unique` reads the existing notes and posts only if none has the same body.

Pending review comments stay visible only to you until published; `glab mr note draft` creates, lists, updates, deletes, and publishes your own. `draft create --file <path> --line <n>` (a range `a:b`, or `--old-line`) anchors a comment to whichever diff version is latest when it runs. For a comment from an earlier inspection, POST it to the MR's `draft_notes` API with a `position` whose `base_sha`, `start_sha`, and `head_sha` are the `diff_refs` that inspection read, so a push in between cannot re-anchor it to lines nobody checked. Change a pending comment's body with `draft update`, which keeps its position; a raw `PUT` to `draft_notes` that omits `position` clears it on GitLab before 19.5. `draft publish <iid> --yes` publishes all of your pending comments on that MR. `draft publish` and `draft delete` prompt for confirmation and fail when not run interactively unless given `--yes`.

## Write Operations

GitLab writes include creating or updating issues/MRs, comments, approvals, labels, merges, pipeline retries, pipeline cancels, and MR metadata updates. Follow the shared authority rules.

Without shared rules, perform requested writes only when authorized for their effects or reversible and visible only to the user.

- The task authorizes creating and pushing non-default task branches and opening MRs in any repository it changes. This includes isolated, reversible previews and force pushes replacing only task commits. Stop for credential exposure, personal, employer or other private data reaching new readers, lost work, releases, shared deployments or charges.
- Merging an MR or pushing directly to the default branch requires explicit user approval for that change or batch. Enable auto-merge only on explicit request. Finish required work and reviews first. Honor prior approval within its scope and conditions. Report and stop if the change differs materially or a premise of approval is false or unresolved.

For `mr approve` or `mr merge`, an action that relies on a review or earlier inspection needs that inspection's recorded URL and `sha`; stop if either is missing. Immediately before the write, refresh the MR, stop if its `web_url` or `sha` differs from the record, and pass the compared SHA with `--sha`; for merge, add `--auto-merge=false` unless the user explicitly requested auto-merge. Refetch afterwards and verify the same head SHA and the resulting approval or merge state.
