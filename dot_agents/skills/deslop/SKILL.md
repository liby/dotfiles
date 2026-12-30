---
name: deslop
description: 'Use when a request asks to clean up, simplify, tidy, trim, shorten, or de-duplicate code, tests, code comments, or ordinary project documentation while keeping behavior, whether it names one file, one kind of artifact such as tests or docs, or the whole recent change, and whoever wrote it; also use before final validation of such changes. It reuses built-in, library, or repository mechanisms instead of hand-written copies; removes redundant tests, comments, and docs, needless guards, wrappers, abstractions, and debug leftovers; corrects or shortens inaccurate or wordy comments and docs; reduces accidental complexity and cost; and verifies type-driven refactors against runtime evidence. Its evidence rules decide what may be removed or rewritten, so read it before the first cleanup edit, even when the cleanup looks obvious. Not for correctness review, new behavior, or behavior-bearing agent instructions.'
argument-hint: "[<target>]"
allowed-tools:
  - Bash(git:*)
  - Bash(rg:*)
  - Read
  - Edit
  - Write
---

Remove what the target does not need while it keeps doing what it does. When unsure, delete a comment or a passage of documentation, because Git keeps it, and leave production code, because a wrong removal ships.

Agent instructions are out of scope: skills, `AGENTS.md`, `CLAUDE.md`, rules, prompts and output styles. Their wording is their behavior. Leave them unchanged and say so.

## Scope

What the request names is in scope whole, whoever wrote it and however old it is. Otherwise the scope is the current change: the branch against its base, the uncommitted edits and the new files, limited to lines the change added, edited or made redundant. If you reformatted, reordered or renamed lines that neither the change nor the repository's formatter needed, return them to the base.

What the change does is intended. Do not undo it.

## Comments and documentation

Go through the comments one by one with a search over the target, because the harmless-looking ones are skipped when reading. Keep a comment only if a later reader would get something wrong without it and could not see it in the code: a reason, a workaround and its issue, a constraint the code cannot express. Check that it is still true, and keep it to one line where possible. Tool directives and license headers stay. Doc comments pass the same test unless users outside the repository read them.

A comment goes when it restates the code, narrates a test, records history or rejected attempts, repeats another comment, says what a check already enforces, or is there because its neighbours have one.

Keep documentation its reader needs for the task they came to do. Remove what mirrors the implementation, repeats another page or is no longer true. Rewrite a wordy or wrong block as a whole instead of adding a correction to it.

## Tests

Keep a test or assertion if it alone fails when the behavior it names breaks, and it survives a refactor. Remove the others. When a change added both a guard and its test, neither justifies the other: keep them only if real input or a contract reaches the guard.

## Code

Before removing or replacing code, show that supported behavior stays the same:

- For structure this change added, a search of the repository is enough. For older or released code, a missing local caller proves nothing.
- Compare a replacement's documented behavior for empty, invalid and edge input, not a few samples.
- Types can be wrong about data. Before removing a guard the types call unnecessary, check fixtures or real samples. If the data breaks the type, keep the guard and name the source in a comment.
- Keep a one-line guard against something irreversible or expensive.

Settle a doubt with a cheap check when there is one. Otherwise leave the code and report what would settle it.

## Work

If you wrote the target in this session, your reasons for each line are still in view and make it look necessary. For more than a few lines, have a subagent that has not seen the session read it with this file and report what it would remove. Make the edits yourself, then have a reader who sees only the diff say which deleted comments they miss.

After the last edit, run the cheapest check that executes the edited code. For a file where only comments changed, show that the code without comments is identical.

Report what you removed by kind, how many comments there were and how many remain with the reasons they stayed, what you left for lack of evidence, and the check's result. If nothing needed cleaning, say so.
