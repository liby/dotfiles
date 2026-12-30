---
name: commit
description: Use for every Git commit, amend or fixup in any repository and whenever a task needs a new branch, including steps inside a larger workflow or through another tool. Follow the target repository's conventions and preserve other staged work. Skip message drafts and switches to existing branches.
argument-hint: "[ticket-number] [additional context]"
allowed-tools:
  - Bash(git:*)
  - Bash(rg:*)
  - Read
  - Write
---

## What to commit

Commit when the user asks, or when the requested result needs it, such as opening a PR or MR. After an implementation request alone, report the changes and leave them uncommitted.

Keep one task on one branch and in one PR or MR per repository, unless the user or the repository splits it or parts must land separately.

A commit is one thing that the user would look for in the PR's list, and an agent later in the history. What changed for the same reason belongs together, whatever kinds of files it touches: code, scripts, prompts, tests, migrations, CI, documentation, review fixes and follow-ups. An audit or cleanup is not such a reason. Group the unrelated things it turned up by the part of the product they affect, choosing parts broad enough that a large audit still gives a short list, and let the body tell the changes apart. Small leftovers go with the closest group. Only something the user asked for or decided in its own right gets its own commit. During a specific task, a later unrelated request or a defect you came across is a separate commit, even in the same file. That a part could be reverted alone is no reason to split.

Before pushing a branch or opening its PR or MR, regroup all its unmerged commits you may rewrite in this way, however they will be merged. Commits do not stay separate because they came from different findings, review rounds or pushes.

If the work continues a commit by the same author already on this branch, amend it, or use `--fixup=<commit>` when it is not the last one. Once that commit is pushed, add a new one, unless force-pushing the branch is authorized and nobody else builds on it. A fixup does not authorize a rebase, and a merge, rebase, cherry-pick or revert already in progress is finished only when the user asks.

Stage by hunk where a file also holds other work. Whatever was staged or edited outside the task stays exactly as it was. A plain commit takes the whole index, so when it holds other work, name the files with `git commit --only -- <paths>`, or build the commit in a separate index when one file mixes both. Set `GIT_INDEX_FILE` on every command that uses that index, the commit included, because it does not carry over to the next call. Then bring the real index up to date for those paths. When a staged-only request includes a secret or what may be one, stop and leave the index alone. Ask only when you cannot tell whose change it is.

For a new branch, read [Create a branch](references/new-branch.md) before choosing its name or base.

## Message

The user's wording and the repository's instructions come first, then the pattern of recent commits written by people, for the changed area when areas differ.

The subject alone must tell a reader of the repository what changed. Start with the verb that names it: allow, deny, add, remove, require, stop, rename. `Let`, `make X do Y` and `improve` hide the kind of change, and so does an area name without its direction. Choose a type prefix by the change, not the verb: allowing something that should have worked is a `fix`.

Add a body when there is something the diff does not show: the reason, a constraint, a trade-off, a consequence. If the request does not give the reason, look in the history or the earlier session where it was decided, and ask one question when neither has it. Leave out file lists, restatements of the subject, rejected attempts, how you investigated and checks you skipped. Tell the user those. When the diff contradicts the stated reason, describe the diff and tell the user.

`chore: keep package binaries and store on one volume`, with a body naming the store that was recreated across volumes, gives the outcome and its reason. `chore: update package manager path` with a body describing the move loses both.

If anyone outside the user's employer can read a remote of the repository, do not name the employer or tie a host, product, project or person to it, even when older commits do. Identifiers in the diff itself may be named.

Refer to another commit by hash only once it is on a remote branch, because amending and rebasing change the others. Name those by subject.

## Commit

Write the message to a new temporary file and run `git commit -F <path>` as its own call, with nothing before it but a `GIT_INDEX_FILE` you need. Wrapping it in other shell commands can change its sandbox access, which hooks and signing need. Keep hooks on. After a hook or signing failure, check HEAD, the index and the files before retrying, because the hook may have changed them.

Commits are unsigned unless the user or the repository wants a signature. Stop on `Bad PIN`. When a card error such as `selecting card failed`, or `Operation cancelled` at the PIN prompt, stops a new commit that nobody needs signed, retry with `--no-gpg-sign`, finish any authorized push and say the commit is unsigned. For an amend or a wanted signature, leave HEAD as it is and report the blocker.

Afterwards check that the commit holds what you meant and nothing else. Report its branch, short hash and subject, what stays uncommitted, and anything included beyond the request.
