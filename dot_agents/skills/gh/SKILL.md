---
name: gh
description: 'Run the GitHub CLI (`gh`) for any GitHub read or write: searching and reading issues, pull requests, discussions, comments, reviews, releases, repository files, and Actions runs and logs; `gh api` calls; creating, editing, commenting on, or merging issues and PRs; and previewing, installing, or updating GitHub-hosted Agent Skills. Load it before the first `gh` command of a task, also when GitHub is only a side lookup inside other work, such as checking upstream issues, community reports, release notes, or CI while researching or debugging something else, and when a request gives a GitHub URL or `owner/repo#123`. It records flag conflicts and silent failures that `gh` help does not show. Not for GitLab, local-only Git work, or editing local skills that have no GitHub source.'
allowed-tools:
  - Bash(gh:*)
  - Bash(git:*)
  - Bash(jq:*)
  - Read
---

Use `gh` for GitHub reads and writes.

## Before a call

Do not run `gh auth status` unless a `gh` command fails with an auth or host error. Report the failing account or host. On a git auth failure, diagnose with `gh auth status` first; do not run `gh auth setup-git` to "ensure" auth, because it rewrites Git's global credential-helper configuration.

Check unfamiliar flags in the subcommand's filtered help. `gh <command> --json` with no field list prints the accepted fields.

For a workflow or behavior neither this skill nor the relevant subcommand's filtered help covers, `gh repo read-file skills/gh/SKILL.md -R cli/cli --ref v<version>`, with the version number `gh --version` prints, returns GitHub CLI's own guide for the installed release. Use it as a syntax and capability reference; this skill governs conflicts, and the guide grants no authorization for writes. Installed command help takes precedence over the guide on CLI behavior. If that read fails, use command help instead.

- In `gh search issues` and `gh search prs`, use `--repo owner/name` for repository scope and pass each other qualifier as its own argument. `gh` quotes a qualifier's value through the end of its argument, so `'GH_HOST in:title repo:cli/cli'` silently searches all of GitHub as `in:"title repo:cli/cli"`.
- `gh api` prints an error body to stdout and exits non-zero. Filter with `--jq` so the call's exit status carries the HTTP error; without `set -o pipefail`, a pipeline takes its last command's exit status, so a pipe into `jq -r .content` prints `null` and exits 0.

## Read

Answer from the complete relevant set. Reduce output by selecting fields and filtering noise without sampling.

- `gh repo read-file PATH -R OWNER/REPO --ref REF` prints a file without cloning. `gh repo read-dir [PATH]` lists a directory.
- Conversation: `gh issue view --json comments` and `gh pr view --json comments` return every comment. The default text view silently omits minimized comments, so request `author,authorAssociation,createdAt,isMinimized,minimizedReason,body`, skip only those minimized as spam or off-topic (compare `minimizedReason` case-insensitively; values include `SPAM`, `spam`, and `off-topic`), count what you skipped, and read every remaining body. Check the comment count before printing bodies: a thread of more than a few dozen comments usually exceeds what one tool result shows, so save the selected JSON once in the task's temporary directory and read it in order in chunks, then report how many comments were read and skipped.
- `gh discussion view N -R OWNER/REPO --json title,body,answered,comments --order oldest --limit 100` puts comments under `.comments.nodes`. Pass `.comments.next` to `--after` until it is null. Keep `--order oldest` on every page, including for replies, because `gh discussion view` defaults to newest first. A comment's preview can omit replies even when `replies.next` is null. If `.replies.totalCount > (.replies.nodes | length)`, replace `N` with the comment's `url`, read `.comments.nodes[0].replies.nodes` and pass `.comments.nodes[0].replies.next` to `--after` until it is null. `gh discussion list --json <fields>` returns an object with `discussions`, `next`, and `totalCount`.
- `gh pr view --comments` and `--json comments` omit inline review comments. Read verdicts with `--json reviews,latestReviews`. Query GraphQL `pullRequest.reviewThreads` for `isResolved`. Include resolved threads unless asked only for open feedback. With `gh api graphql --paginate`, use `$endCursor` and request `pageInfo{hasNextPage endCursor}` only for `reviewThreads`. A nested `pageInfo` returned first can stop pagination before the last thread. If a thread's `comments.totalCount` exceeds the comments returned, fetch the rest through its `id` with a separate `comments` cursor.
- `gh pr view N --json files,changedFiles` can return only the first 100 files. Compare `.files | length` with `.changedFiles` before relying on the list. If it is short, or `gh pr diff` fails above 300 files even with `--name-only`, use `gh api 'repos/OWNER/REPO/pulls/N/files' --paginate` for paths and patches. The API lists at most 3000 files and can omit large patches. Check the count again and use a local diff of the base and head commits for missing files or patches.
- Save `gh run view <run-id> --log-failed` or `--log` in the task's temporary directory. Matrix failures can produce hundreds of KB. Read around `##[error]` first, since broader markers like `FAIL` can match every package. Both commands refuse while any job is still running, even for a job that already failed. Read that job's log with `gh api --allow-escape-sequences 'repos/OWNER/REPO/actions/jobs/JOB/logs'`. In `gh pr checks N --json name,bucket,link`, a link outside `/actions/runs/` points to external CI whose logs `gh` cannot read.
- Wait for a PR's checks with one `gh pr checks <PR URL> --watch --fail-fast` run and act on its exit status: 0 passed, unless a row's second column reads `fail`, which with exit 0 marks a cancelled check; 1 failed; or, with `no checks reported` right after a push, not started yet. Run it in the background in Claude Code, except in an agent-team teammate, which a background completion does not wake once it has ended its turn: there, run it in the foreground as `timeout 540 gh pr checks …` with the Bash call's longest timeout, and run it again after exit 124. Do not pipe it into another command, which loses that status, poll with `sleep`, or pick a run with `gh run list --limit 1`, which can belong to another commit.

## Pull Requests

At the first inspection of an existing PR, record its `url` and `headRefOid` with the evidence. A review or inspection from another workflow can serve as a later merge baseline only when it carries that exact URL and OID. `mergeable` reads `UNKNOWN` while GitHub is still computing it, which is not a conflict.

GitHub pending-review comments remain visible only to their author until the review is submitted. When that unpublished form satisfies the authorized outcome, create it with `gh api -X POST 'repos/OWNER/REPO/pulls/N/reviews' --input FILE`, omitting `event`, setting `commit_id` to the recorded `headRefOid`, and giving each `comments[]` entry `path`, `line`, `side`, and `body`; `gh pr review` always submits. Submitting the review is a separate publishing action. Do not treat a draft PR as an invisible saved draft.

A PR title and body describe the complete change against the resolved base. Resolve that base from the user's request, the branch's `branch.<name>.gh-merge-base` setting, or the repository default branch, never an assumed `main` or `master`. Read an existing PR's full patch with `gh pr diff` and its metadata with `gh pr view --json baseRefName,headRefName,headRefOid,url`; for a new PR read `git log <base>..HEAD` and `git diff <base>...HEAD`. Follow the repository PR template when one exists. Without authorization for `gh pr create` or `gh pr edit` on that target, return the title and body in chat; after a write, return the PR URL instead of them.

## Stacked Pull Requests

Before building on another unmerged PR's branch, splitting one change into dependent PRs, grouping, rebasing, retargeting, syncing, or merging a chain of dependent PRs, merging a PR that belongs to a stack or that `gh pr merge` refuses as stacked, or the first `gh stack` command, load and follow the [stacked pull requests workflow](references/stacked-prs.md).

## Agent Skills From GitHub

Before the first `gh skill` command for preview, install, or update, load and follow the [GitHub-hosted Agent Skills workflow](references/agent-skills.md).

## Write Operations

GitHub writes include issue and PR creation, PR edits, comments, labels, closes, merges, releases, workflow dispatches, skill installs, and skill updates. Follow the shared authority rules.

Without shared rules, perform requested writes only when authorized for their effects or reversible and visible only to the user.

- The task authorizes creating and pushing non-default task branches and opening PRs in any repository it changes. This includes isolated, reversible previews and force pushes replacing only task commits. Stop for credential exposure, personal, employer or other private data reaching new readers, lost work, releases, shared deployments or charges.
- Merging a PR or pushing directly to the default branch requires explicit user approval for that change or batch. Enable auto-merge only on explicit request. Finish required work and reviews first. Honor prior approval within its scope and conditions. Report and stop if the change differs materially or a premise of approval is false or unresolved.

For `gh pr merge`, a merge that relies on a review or earlier inspection needs that inspection's recorded URL and `headRefOid`; stop if either is missing. Immediately before the write, refresh the PR, stop if its URL or `headRefOid` differs from the record, and pass the compared OID with `--match-head-commit`. With `--auto`, GitHub compares that OID only when auto-merge is enabled and later merges whatever head passes the checks, so unless the user asked for auto-merge, wait for the checks and merge without it. When the base requires up-to-date branches, a pull request whose `mergeStateStatus` is `BEHIND` cannot merge, and auto-merge never updates the branch itself: run `gh pr update-branch --rebase`, or rebase and push, record the new head once the PR's diff shows no change from the reviewed one, and wait for the checks again. Refetch afterwards and verify the same head OID and the resulting merge state.

GitHub renders every single newline in issue, PR, and comment bodies as a line break, so keep each paragraph on one line, and put every `@` that is not a deliberate mention in backticks, including scoped package names such as `@scope/pkg`, because GitHub can notify the account or team of that name.

When creating public issues, PRs, or comments, mask personal information: hostnames, local directory paths, email addresses, repo URLs that should not be public, tokens, and raw debug output.
