---
name: gh
description: 'Run the GitHub CLI (`gh`) for any GitHub read or write: searching and reading issues, pull requests, discussions, comments, reviews, releases, repository files, and Actions runs and logs; `gh api` calls; creating, editing, commenting on, or merging issues and PRs; and previewing, installing, or updating GitHub-hosted Agent Skills. Load it before the first `gh` command of a task, also when GitHub is only a side lookup inside other work, such as checking upstream issues, community reports, release notes, or CI while researching or debugging something else, and when a request gives a GitHub URL or `owner/repo#123`. It records flag conflicts and silent failures that `gh` help does not show. Not for GitLab, local-only Git work, or editing local skills that have no GitHub source.'
allowed-tools:
  - Bash(gh:*)
  - Bash(git:*)
  - Bash(jq:*)
  - Read
---

## Calls

- Check a flag in the subcommand's help before guessing. `gh <command> --json` with no fields lists the fields. For anything else, `gh repo read-file skills/gh/SKILL.md -R cli/cli --ref v<version>` prints GitHub's own guide for the installed release. It explains syntax and authorizes nothing.
- On a Git sign-in failure, start with `gh auth status`. `gh auth setup-git` replaces the credential helpers in the user's global Git configuration, so do not run it.
- `gh search issues` and `gh search prs` quote a qualifier through the end of its argument, so `'GH_HOST in:title repo:cli/cli'` silently searches all of GitHub. Use `--repo owner/name` and pass every other qualifier as its own argument.
- `gh api` prints an error body to stdout and exits non-zero. Filter with `--jq`, or set `-o pipefail` before piping, or an error reads as `null` with exit 0.

## Reading

Narrow the fields, not the set: answer from all comments, files or runs that matter, and say what you skipped. Save long threads and logs to the task's temporary directory and read them in chunks.

- Comments: the text view hides minimized comments. Request `--json comments` with `isMinimized` and `minimizedReason`, and skip only spam and off-topic ones (the value's case varies).
- Discussions: `gh discussion view N -R OWNER/REPO --json title,body,answered,comments --order oldest --limit 100` returns `.comments.nodes`. Pass `.comments.next` to `--after` until it is null, with `--order oldest` on every page because the default is newest first. Replies can be cut even when `replies.next` is null: when `.replies.totalCount` exceeds the nodes, pass the comment's `url` as `N` and page through `.comments.nodes[0].replies` the same way. `gh discussion list --json` returns an object with `discussions`, `next` and `totalCount`.
- PR feedback: `--comments` and `--json comments` omit inline review comments. Verdicts are in `--json reviews,latestReviews`, inline threads in GraphQL `pullRequest.reviewThreads` with `isResolved`. With `gh api graphql --paginate`, use `$endCursor` and request `pageInfo{hasNextPage endCursor}` only for `reviewThreads`, because a nested one can stop the paging early. Fetch the rest of a long thread through its `id`.
- PR files: `--json files` can stop at 100, so compare it with `changedFiles`. `gh pr diff` fails above 300 files. Then use `gh api 'repos/OWNER/REPO/pulls/N/files' --paginate`, which stops at 3000 and can omit large patches, and a local diff for what is missing.
- Run logs: save `gh run view <run-id> --log-failed` and look for `##[error]` first. It refuses while any job runs. A finished job's log is at `gh api --allow-escape-sequences 'repos/OWNER/REPO/actions/jobs/JOB/logs'`. In `gh pr checks N --json name,bucket,link`, a link outside `/actions/runs/` is external CI that `gh` cannot read.
- Waiting for checks: run `gh pr checks <PR URL> --watch --fail-fast` once, in the background in Claude Code, without a pipe that would hide its status. Exit 0 means passed unless a row says `fail`, which then marks a cancelled check. Exit 1 means failed, or not started when it prints `no checks reported`. `gh run list --limit 1` can show another commit's run.

## Pull requests

- Take the base from the request, the branch's `branch.<name>.gh-merge-base` setting or the repository's default branch, and describe the whole change against it. Follow the repository's template. If you may not create or edit the PR, return the title and body in chat, otherwise its URL.
- When you first inspect a PR, record its `url` and `headRefOid`. `mergeable: UNKNOWN` means GitHub is still computing it.
- Pending review comments are visible only to their author. Create them with `gh api -X POST 'repos/OWNER/REPO/pulls/N/reviews' --input FILE` without `event`, with `commit_id` set to the recorded `headRefOid` and `path`, `line`, `side` and `body` for each entry of `comments[]`. `gh pr review` always submits, and a draft PR is public.
- For PRs that depend on each other, and before the first `gh stack` command or when `gh pr merge` refuses a PR as stacked, follow [stacked pull requests](references/stacked-prs.md).
- Before the first `gh skill` command, follow [GitHub-hosted Agent Skills](references/agent-skills.md).

## Writing

- GitHub shows every single newline in a body as a line break, so keep each paragraph on one line. Put an `@` that is not a mention in backticks, including `@scope/pkg`, because it can notify that account.
- In public text, leave out hostnames, local paths, email addresses, private repository URLs, tokens and raw debug output.
- Do not create a merge commit unless the user or repository asks for one.
- Just before a merge, refresh the PR, stop if its URL or `headRefOid` differs from the one that was reviewed, or if a merge that depends on a review has no record of them, and pass that OID with `--match-head-commit`. `--auto` checks the OID only when it is switched on and later merges any head that passes, so wait for the checks and merge without it unless the user asked for auto-merge.
- `mergeStateStatus: BEHIND` blocks a merge when the base requires up-to-date branches, and auto-merge does not update the branch. Run `gh pr update-branch --rebase`, or rebase and push. Record the new head once the PR's diff is unchanged, and wait for the checks again.
- Afterwards, read the PR again to confirm the head and the merge.
