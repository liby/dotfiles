## Execution Host

Use `mktemp` and print paths needed later. Remove only scratch paths you created and retained, never wildcard or prefix matches. Keep worktrees outside checkouts in `~/Code/worktrees` or, temporarily, `mktemp -d` itself.

Run headless browser jobs on a dedicated automation binary such as Chrome for Testing, never the Google Chrome app, with a finite deadline and teardown of the browser processes they start.

Override saved routing with `claude --subscription` or `claude --gateway`.

For Codex in a directory you created for the task, pass `-c 'projects={"<path>"={trust_level="trusted"}}'` with `<path>` from `pwd -P` there. This keeps trust out of the user's config even with `--ephemeral` or `--sandbox read-only`. For a requested read-only Codex launch, report that this Mac's managed permission profile retains write access.
