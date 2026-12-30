#!/usr/bin/env bash
cat <<'EOF'
<compaction-instructions>

The next agent works from this summary alone. When space is short, keep what the user's latest instruction needs first, then the rest in this order:

1. Decisions with their reasons and the alternatives rejected.
2. Resolved user requests, one line each, with the commit, PR or file that holds the result. Cite an artifact instead of retelling it, and say whether the request is still open, because an artifact alone does not show that it is finished.
3. Work in progress: uncommitted edits with their paths, and each step with its latest result. A check, commit or background run that has finished is not pending. For background work still needed, keep its exact handle and make collecting its result the next step.
4. What failed and why, including missing commands and blocked command forms with the alternative that worked.
5. The last known directory, branch and environment overrides, as a snapshot to check before the first change.

Anything handed to the user or waiting on another party may have moved on since you last saw it. Record what you saw and when, mark the current state unchecked, and leave it out of pending work, next steps and items to report; if the current request depends on it, make checking it a next step.

Copy identifiers exactly: UUIDs, hashes, URLs, paths, branches and numbers. Never copy a secret, even one that tool output showed; name where it is kept. Mark a claim nobody checked in this session as `unverified`. For tool output, keep the verdict and drop the rest.

</compaction-instructions>
EOF
