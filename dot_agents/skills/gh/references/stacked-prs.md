# Stacked Pull Requests

Use a stack for dependent PRs. Each PR targets the branch below it so reviewers see only that layer. Keep unrelated changes separate. `gh stack` prints the trunk first, as in `(main) <- models <- api`. The bottom PR (`models`) merges first.

## Keep every command non-interactive

In a terminal pane, pipe `gh stack` commands through `cat` under `set -o pipefail` to avoid blocking on prompts or menus. An agent's shell tool normally has no terminal.

With more than one remote, pass `--remote <name>` to `push`, `submit`, `sync`, `rebase`, and `link`.

`gh stack view --json` writes the stack to stdout and status to stderr. A branch's `base` is the parent SHA it was last known to contain, which can be older than the parent's tip.

## Build and publish

`gh stack init a b c` lays down the chain bottom to top and checks out the last branch unless another worktree has it. It adopts branches that exist and creates each missing one from the branch before it, so naming an unmerged PR's branch first makes that PR the bottom layer. It looks only at local branches: one that exists only as `origin/<branch>` is recreated from the branch below, and the next push overwrites the PR with it, so first make each adopted PR branch's local ref match that PR's `headRefOid`. To change a lower layer, check it out, commit there, run `gh stack rebase --upstack`, and return with `gh stack top`.

`gh stack push` fetches first, so `--force-with-lease` does not protect commits others pushed before that fetch. Before every push, check each active branch with `git ls-remote` and stop on an unexpected tip.

Open each PR with `--base` set to the branch below it. Group existing PRs bottom to top with `gh stack link --base <trunk> <pr-number>...`. It retargets each PR to the branch below it and the bottom PR to `--base`. Pass PR numbers because `link` creates a PR with a generated title for a branch without one. `gh stack submit` does this for every missing PR, and `--open` marks new and existing PRs ready for review.

If `link` or `submit` reports stacking unavailable, tell the user and leave any PRs already opened as ordinary PRs.

## Keep the stack current

`gh stack sync` fetches, fast-forwards the trunk, cascade-rebases each layer whose parent moved or merged (squash merges included), pushes, and links open PRs; it never opens PRs, and `--prune` deletes local branches of merged PRs. When the local and GitHub stacks have diverged, it can print `Sync aborted` and still exit 0, so check its output before assuming it synced. To keep GitHub's version, run `gh stack unstack --local` and `gh stack checkout <stack-number>`; to keep the local one, rebuild it as for a reorder below.

`rebase` and `sync` also rewrite each affected branch in the clean worktree that has it checked out, including one another session is working in, and their lock coordinates only `gh stack` processes; check `git worktree list` first. Never delete the stack lock files.

There is no non-interactive reorder, rename, or removal. Record the trunk and branch order from `gh stack view --json` and fix the Git ancestry with ordinary rebases. Then run `gh stack unstack`, which drops the local stack as well as the GitHub one, `gh stack init --base <trunk> <branches>...` to adopt the branches in their new order, and link the PRs again; PRs and branches survive `unstack`.

## Merge

Merging a stacked PR includes every unmerged PR below it. `gh pr merge` cannot merge a stacked PR.

Without a terminal, bare `gh stack merge` targets the whole current stack without prompting. Specify the PR and method explicitly. Even then it sends no head commit. For a merge based on an earlier inspection, follow the URL and head checks in `SKILL.md` and use the asynchronous endpoint with the top PR's recorded OID as `sha`. The stack's linear history fixes the lower layers at that head. Pass `merge_method` for a direct merge. On a merge queue, send `sha` alone because the queue sets the method and rejects `merge_method`.

```bash
gh api -X PUT 'repos/OWNER/REPO/pulls/N/merge-async' -f sha=HEAD_OID -f merge_method=METHOD --jq '.status, .details.uuid'
gh api 'repos/OWNER/REPO/pulls/N/merge-async/UUID' --jq '.status, .details.message'
```

Only a `pending` response has a `uuid`; poll it until the status changes. When a request for that PR already exists, the PUT fails with HTTP 409 and prints the existing request's raw body: poll its `uuid` only when its `details.expected_head_sha` and `details.merge_method` match yours, otherwise tell the user. `merged` is done, `enqueued` means the base branch's merge queue took the stack, and `failed` merged nothing. The status can stay `pending` for minutes after the PRs already show `MERGED`, so read the top PR's `state` at each poll too. After `merged`, run `gh stack sync` to update the local branches.

If `gh stack merge` exits 4, check the PRs before retrying. Polling may have stopped after GitHub accepted the merge. If `Required status check ... is expected` reflects a moved base that requires up-to-date branches, run `gh stack sync`, wait for every layer's checks and retry with the new top OID.
