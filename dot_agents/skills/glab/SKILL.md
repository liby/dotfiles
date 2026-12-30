---
name: glab
description: 'Run the GitLab CLI (`glab`) for any GitLab read or write: merge requests with their diffs, discussions, and descriptions, issues, pipelines and job logs, users, repository files, and `glab api` calls; creating or updating MRs and issues, commenting, pending review comments, approving, and merging. Load it before the first `glab` command of a task, also when GitLab is one step inside other work, such as fetching an MR during a code review, checking a pipeline while debugging, or updating an MR after a push, and when a request gives a GitLab URL or mentions `glab`. It records host routing, flag, and silent-failure traps that `glab` help does not show. Not for GitHub or local-only Git work.'
allowed-tools:
  - Bash(glab:*)
  - Bash(git:*)
  - Bash(jq:*)
  - Read
---

## Calls

- `glab` sends every request, one with `-R group/project` included, to the host of the current checkout, or outside one to the configured default or `gitlab.com`. `GITLAB_HOST` overrides this, and a command that needs the checkout's project then fails if no remote matches. A `host` in the configuration file falls back to another GitLab remote when none matches, so it does not prove where a request goes. For a project elsewhere, pass `-R` with its full URL to every command, `glab api` included, where it also fills `:id` and `:fullpath`. Use `--hostname` only for endpoints without a project. A request to the wrong host answers 401, 403 or 404 or returns an unrelated project with the same path, without naming the host.
- Check a flag with filtered help, such as `glab mr merge --help | rg -- --sha`. For anything else, `glab skills get glab` prints the guide of the installed version. It explains syntax and authorizes nothing.
- `glab api` prints an error body to stdout and exits non-zero, so start a pipeline with `set -o pipefail;`, or the error reads as `null` with exit 0. Leave stderr out of the pipe, and save the output before cutting it, because `head` kills glab and pipefail then reports 141. `--jq` filters each page separately.
- Other commands print JSON with `-F json`, and take `--jq` only together with it.
- Quote every API path with `?`, `[` or `*` for zsh. Pass a value that contains `/`, such as a ref or file path, as `:<name>` with `--placeholder <name>=<value>`.
- `glab api -F` parses a value that starts with `@`, `[` or `{`, so send literal text with `-f`. Pass a nested object whole, as in `-F 'position={...}'`, because bracketed names such as `position[new_line]` are rejected in a JSON body. Any field turns the request into a `POST` unless you pass `-X GET`.
- `glab ci view` and `glab ci trace` without a job are interactive. `glab ci retry` takes a job; retry a pipeline with `glab api -X POST projects/:id/pipelines/<id>/retry`.

## Reading

Narrow the fields, not the set: raw objects are mostly users, links and metadata. Say what you skipped. Save what is long or needed again to the task's temporary directory.

- A file: `glab api 'projects/:fullpath/repository/files/:path/raw?ref=<ref>' --placeholder path=<file-path>`.
- MRs by text: `glab api -X GET search -f scope=merge_requests -f 'search=<text>' --paginate --output ndjson`, or `groups/<id>/search` or `projects/:fullpath/search`. It also matches comments, so check where a hit matched. Search one item at a time: the API is rate-limited per user, and parallel `merge_requests?scope=all&search=` requests have slowed the host for everyone.
- Discussion: read the `discussions` API with `--paginate`, because `glab mr view --comments` and the `notes` endpoint lose the threads. Emoji reactions are only in `projects/:fullpath/merge_requests/<iid>/notes/<note_id>/award_emoji`. For open feedback only:

  ```bash
  set -o pipefail; glab api projects/:fullpath/merge_requests/<iid>/discussions --paginate --output ndjson | jq -c '
    select(any(.notes[]; .resolvable and (.resolved | not)))
    | {path: (.notes[0].position.new_path // "general"), line: (.notes[0].position | .new_line // .old_line),
       notes: [.notes[] | {author: .author.username, body}]}'
  ```

- Diff: list the paths with `set -o pipefail; glab api 'projects/:id/merge_requests/<iid>/diffs' --paginate --output ndjson | jq -c '{new_path, generated_file, collapsed, too_large}'`, then read `glab mr diff --raw` without lockfiles, generated and vendored files. Read `collapsed` and `too_large` paths from local Git at the MR's `diff_refs`. Past GitLab's diff limits both commands leave files out, so compare the list with local Git for a large MR.
- Failed CI: `glab ci get --merge-request <iid> --status failed --with-job-details -F json`, then `glab api projects/:fullpath/jobs/<job-id>/trace`, searched for the error. A fork's pipeline gives 404 here: use `head_pipeline.project_id` of `glab mr view <iid> -F json` as the project. When the pipeline failed but no listed job did, except those with `allow_failure`, look in `projects/:id/pipelines/<id>/bridges` and repeat for each failed `downstream_pipeline.id`.

## Waiting for a pipeline

Use the wait command the project's instructions name if it only reads, and go by its own exit codes. Otherwise use `scripts/ci-wait <MR URL>` from this skill's directory, once and in the background in Claude Code. An external review can keep a pipeline `running` forever, so do not poll its status.

`ci-wait` exits 0 on success, 1 on failure, cancellation or skip, 124 after `--timeout` (default 45m), and 2 when something other than a runner is pending. On 2, open the URL it prints: a check may still be processing, or a manual job, a review or a visual report is waiting. Give the user those links, and ask once, with your recommendation, only for a decision or approval you need.

## Merge requests

- Describe the whole change against the target branch, which comes from the MR, the user or the repository's default. Follow the templates in `.gitlab/merge_request_templates/`. If you may not create or update the MR, return the title and description in chat, otherwise its URL.
- When you first inspect an MR, record its `web_url` and `sha`.
- A draft MR is visible to the project and can start pipelines, so it is no place for an unpublished text.
- Assign a new MR to the authenticated user (`glab api user`) unless the request names someone, because GitLab assigns nobody.
- Pass text through quoted heredocs whose delimiters do not occur in it. `--description -` opens an editor, `--description-file -` reads stdin:

```bash
IFS= read -r MR_TITLE <<'MR_TITLE_END_7Q4'
<title>
MR_TITLE_END_7Q4
glab mr update <iid> --title "$MR_TITLE" --description-file - --yes <<'MR_DESCRIPTION_END_7Q4'
<description>
MR_DESCRIPTION_END_7Q4
```

## Comments

- Send the body to `glab mr note create <iid>` or `glab issue note <iid>` on stdin. Name anything in another project by its full URL, because `#123` and `!456` resolve in the project the text is in.
- Reply in a thread with `glab mr note create <iid> --reply <discussion-id>`. Issues have no such flag: POST to `projects/:id/issues/<iid>/discussions/<discussion-id>/notes` with `-F body=@<file>`. When it is unclear whether a top-level MR comment was posted, repeat it with `--unique`.
- Pending comments are visible only to you. `glab mr note draft create --file <path> --line <n>` (or `a:b`, or `--old-line`) attaches to the newest diff. To keep a comment on the lines you read, POST it to the `draft_notes` API with a `position` from the `diff_refs` you recorded. Edit with `draft update`. `draft publish <iid> --yes` publishes all of yours, and it and `draft delete` need `--yes` when not interactive.

## Writing

Never hand the user a pending visual review you have not inspected. Look at both images of every change, explain each against the request, fix clear regressions within the task, then ask once with your recommendation. Accepting it does not authorize merging, or the reverse. Just before accepting, read the pending list again, because a rerun can change what a bulk action covers. To find the images of a `vrt-report` comment, follow [visual reports](references/visual-report.md).

Just before approving or merging, refresh the MR, stop if its `web_url` or `sha` differs from the one that was reviewed, or if a step that depends on a review has no record of them, and pass that SHA with `--sha`. Merge with `--auto-merge=false` unless the user asked for auto-merge. Afterwards, read the MR again to confirm the head and the result.
