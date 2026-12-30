# Create a branch

## Name

Use the name or prefix the user or the repository's instructions give. Otherwise follow the pattern of recent branches:

`git for-each-ref --sort=-committerdate --count=30 --format='%(refname:lstrip=2)' refs/heads refs/remotes`

With no pattern, use `feature/`, `bugfix/` or `hotfix/`. A prefix your runtime adds by default, such as `codex/`, is not a pattern.

Put a ticket number right after the prefix in its own case, then name the change: `bugfix/PROJ-3456-restore-login-redirect-state`. Do not repeat the prefix as a verb (`bugfix/fix-login`) or use one that hides the change (`improve`, `polish`, `streamline`).

When the change fixes an error-tracker issue whose project links to a ticket tracker, such as Sentry with Jira, use the ticket linked to that issue. If there is none, show the user the ticket you would create from it and wait for approval before creating the ticket and the branch.

## Base

Start from the current commit unless the user or the repository names a base. Local remote-tracking refs are good enough unless a fresh base is required. To refresh one ref without touching others, use this form, because a bare `<branch>` source under `fetch.prune` deletes the tracking ref:

`git fetch --no-prune --no-tags --refmap= <remote> refs/heads/<branch>:refs/remotes/<remote>/<branch>`

If the base is another commit and the checkout has uncommitted changes, create the branch in a new worktree, or stop, unless the user asked to carry them over.

If the name exists locally or on a remote, stop and say so. Create the branch with `--no-track`, so that a later push cannot go to the base: `git switch --no-track -c <name> [<base>]` or `git worktree add --no-track -b <name> <path> [<base>]`.

Report the name and, when you used a base, its ref and short commit.
