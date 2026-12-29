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

## Choose the target

Commit when requested or needed to deliver the requested result, such as opening a PR or MR. For an implementation request alone, report the prepared changes. Resolve the delivery repository, checkout and branch or detached HEAD from the request and source ownership. Linked worktrees have separate delivery states. Run plain `git` in the target checkout or use `git -C <checkout>` from elsewhere.

Pass each path as its own quoted `':(top,literal)<path>'` argument. Put options before `--`. Keep literal pathspecs local to the command so hooks retain their normal matching.

Record HEAD (or the unborn branch) and the index before any mutation. Check for a merge, cherry-pick, revert or rebase in progress. Finishing one requires authorization. Inspect staged, unstaged and untracked changes separately. Keep ciphertext out of diffs. Keep secret plaintext and unresolved potentially secret content out of staging and commits. If a staged-only request would include either, stop with the index intact.

Keep a task's commits together on one branch in one PR or MR per repository, even with squash merges. Split only when the user or repository requires it or parts must land separately.

If the task needs a new branch, read [Create a branch](references/new-branch.md) before choosing its name or base. Create it before selecting changes. A branch-only request ends with the branch report. If creation stops, leave dependent changes uncommitted.

## Choose the commit

Honor the user's grouping, staged-only selection, hand-picked hunks and named amend or fixup target. Check an exclusion inherited from a summary or handoff against the original instruction and current request.

Keep one request's work together through follow-up reviews, corrections and extensions, including the tests, migration and documentation it needs. Fixes inside the requested review scope belong to it even when they predate the request. Multiple independently revertible fixes can serve the same request. Split a later unrelated request or incidental defect, even in the same file, unless the user bundled them. Follow an explicit request for separate commits.

When an existing commit on this branch already holds that work and belongs to the same author, amend it at HEAD or use `--fixup=<target>` for an earlier commit. Match the work the user is pursuing, even if a different commit introduced the lines. A remote-tracking branch containing the target calls for a new commit unless force-pushing that branch is authorized and nobody else builds on it. A fixup gives no authority to rebase or autosquash.

## Protect the index

Preserve every index entry and staged hunk outside the unit throughout the operation. For staged-only work, commit the index as given, including partially staged files. Otherwise include unstaged changes known to complete this delivery. Ask only when missing attribution prevents an exact selection.

- When the selected files' working copies contain exactly the unit and their index entries hold no excluded hunks, `git commit --only -- <paths>` preserves other staged files. Add a new path to the index before naming it. A message-only amend uses `git commit --amend --only` with no paths.
- When the index holds nothing outside the unit, stage its remaining changes, using `git apply --cached` for selected hunks, and commit the index.
- If neither method preserves the selection, build the unit in a separate index. Set `GIT_INDEX_FILE` on every command that uses it. After committing, reconcile the shared index for the unit paths with the new commit, preserving excluded staged hunks. Stop before writing if these boundaries cannot be preserved.

## Write the message

Read any message configuration and several recent non-merge messages written by people (not bots) in this repository, narrowed with `-- <changed paths>` when the convention varies by area, and follow their language, tense, subject case, and scope or type prefix; the user's exact wording and repository instructions come first. Only when nothing establishes a convention, use an imperative subject near 50 characters without a trailing period and a body wrapped near 72; accuracy beats length.

The subject alone, without the request or the body, must tell a repository reader the primary changed behavior or boundary. Lead with the verb that names the change, such as allow or deny for a permission, add or remove for a capability, require, stop, or rename for a behavior; `let`, `make`, or `have X do Y` narrates what something can now do and hides the kind of change. Do not hide a replacement, removal, or direction of change behind an area name or a generic improvement claim. When the repository uses type prefixes, derive the type from the verified primary change, not the verb: allowing or adding something that should already have worked is still a fix.

When a body would add no material context, use the subject alone unless the repository requires a body. Before writing the body, name why each change is in this commit. A diff shows what changed, not why; when the request and conversation do not state a reason, a body that restates the change does not supply one. Recover it from the repository when the branch's own work does not explain the change, and from the earlier session where it was settled when that happened with another agent, in another directory, or in an earlier conversation; take only the reason from there, because the current diff decides what changed. If specific searches find nothing, ask one specific motivation question.

The body carries supporting changes and the material reasons, constraints, trade-offs, and non-obvious consequences, and keeps that rationale through amends and consolidation. Check each claim against the baseline and the delta. Leave out unsupported causes, file inventories, restatements of the subject, and narration of the investigation, local environment, rejected attempts, or skipped checks; those go in the final report. When the diff contradicts the stated motivation, describe the diff in the message and put the contradiction in the final report instead of stopping to ask.

`chore: keep package binaries and store on one volume`, with a body naming the cross-volume store recreation that motivated it, states the outcome and its reason; `chore: update package manager path` with a body restating the move loses the reason.

When people outside the user's employer can read any remote of the repository, the message must not name the employer or tie a host, internal product, project, or person to it unless the user says it may; describe such things generically, but name an identifier the diff itself contains. A mention already in the repository's history is not permission.

- Use backticks for code references and keep each pair on one line; a literal longer than the wrap width may exceed it.
- Name another commit by short hash only when the result depends on it and a remote-tracking branch already contains it; amend, fixup, and rebase change unpushed hashes, so name those by subject. Omit "this commit".
- A fixup keeps Git's generated `fixup!` subject, or `fixup! <target-hash>` when two commits share the target's title. An unsquashed fixup does not complete a requested consolidation.

## Commit and report

Resolve hooks from Git configuration and inspect any whose behavior has not been established for the task. Immediately before committing, compare HEAD and the staged set with the recorded target and intended changes, including anything missing or added since selection. For an amend, review the whole replacement against its parent (the empty tree for a root commit). Reread the message for a self-contained subject, material rationale if there is a body, and the owner's spelling. Preserve exact quotations, trailers and dictated text.

When supplying a message, write it to a new runtime temporary file. Pass the absolute path returned by the write to `git commit -F <path>` in a separate call. Keep this a plain Git invocation whenever staging and signing allow. Shell wrappers can change sandbox access for hooks and signing, and `$TMPDIR` may resolve differently between calls.

For default OpenPGP signing on a Mac in Rex (`commit.gpgSign` enabled, global `user.signingKey`, no program override), [choose the signing Mac](references/signing.md) before the first PIN prompt. Keep plain Git for other policies and explicitly unsigned work.

Keep hooks enabled. After a hook or signing failure, inspect HEAD, index and working tree before retrying. Stop on refusal or `Bad PIN`. Reconcile unknown outcomes before retrying. Try the next authorized silent signer only for an unavailable card before PIN or `No pinentry` on a silent attempt.

If no signer remains or the PIN prompt returns `Operation cancelled`, stop signing. Leave an unsigned HEAD intact. For a new commit, unless a signature is required, run `git commit --no-gpg-sign` with the original arguments, complete any authorized push and report the unsigned commit. For other failures, recover the signer or report the blocker.

Verify the original checkout and target branch or detached HEAD, then the new commit's parent, tree and message, then inspect its index and working tree. Reconcile an unexpected commit only within existing authority. Report the checkout, branch or detached HEAD, short hash and subject. Mention changes included beyond the original staging, preserved staged work, remaining edits or untracked files, and verification gaps when present. Use counts for protected or unresolved material. If a requested commit is missing, name it and the blocker.
