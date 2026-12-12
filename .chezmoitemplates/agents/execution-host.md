## Execution Host

Put a task's scratch under one `mktemp -d` directory and print paths needed later. When the task no longer needs them, remove what you created: scratch paths you retained, never by wildcard or prefix match; browser tabs, windows and tab groups; and processes or servers you started. Before removing scratch that an earlier context or another agent created, recheck its record, such as a handoff list, and that no running job still uses it. Keep deliverables and what awaits the user. Keep worktrees outside checkouts in `~/Code/worktrees` or, temporarily, `mktemp -d` itself.

The `claude` launcher uses its saved subscription or gateway mode unless `--subscription` or `--gateway` is its first argument; pass one when you know the task's route.

For Codex in a directory you created for the task, pass `-c 'projects={"<path>"={trust_level="trusted"}}'` with `<path>` from `pwd -P` there. This keeps trust out of the user's config even with `--ephemeral` or `--sandbox read-only`. For a requested read-only Codex launch, report that this Mac's managed permission profile retains write access.
