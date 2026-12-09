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

Remove what the target does not need while it keeps doing what it does. How much evidence a removal needs depends on what a wrong one costs:

- A comment or a passage of ordinary documentation: deleting it cannot change behavior and Git keeps the text, so it stays only for a reason under Comments and documentation, and when you are unsure it goes.
- A test or assertion: it stays when it meets the bar under Tests. Name the fault it alone catches, or remove it.
- Production code: a wrong removal ships, so remove or restructure it only with the evidence under Production code, and when you are unsure it stays.

Agent instructions are out of scope: skills, `AGENTS.md` or `CLAUDE.md`, agent rules, prompts, and output styles, with the examples and prose inside them. Their wording is their behavior, so leave their bytes unchanged even inside a mixed change and name them in the report as not cleaned.

## Scope

A target the request names is in scope as a whole, whoever wrote it and however old it is. Without one, the scope is the current change: the union of the upstream-or-default `base...HEAD` diff, the staged and unstaged diffs, and the untracked files the change added. Within a change, only what it added, substantively modified, or made redundant is in scope; sitting in a changed file does not bring older code in. If no base resolves, use the working tree and say so.

Treat what the change does as intended. Returning code to the base is a behavior change, except for diff noise: a hunk that only reformats, reorders, renames, or rewords lines the change did not need goes back to the base bytes when this session produced it and no repository formatter requires it.

## Comments and documentation

A comment stays when it tells a later maintainer or agent something they could not readily infer from the code, tests, and types and would get wrong without it: a non-obvious reason, the workaround, issue, or specification a value follows, or a constraint the code cannot express. Check that it is still true. It is usually one line. Tool directives and license headers are part of the code and stay. A doc comment gets the same test as any other comment, unless it documents an API that users outside the repository read documentation for.

These are not reasons to keep one:

- It restates the code, a name, or a signature, or narrates a test's steps.
- It records history, what was tried or rejected, or a note to a reviewer. The commit message holds those.
- The same fact is stated in another place. Keep the copy nearest the code it constrains and remove the others.
- A check already enforces it.
- Neighbouring items carry one, or the file's style gives every item one.

Judge ordinary project documentation by the task its reader came to do. Remove passages that mirror the implementation, repeat another document, or make claims the code no longer supports. Rewrite a surviving block that is inaccurate or wordy as one coherent block in its own language, instead of appending a correction to it.

## Tests

A test or assertion stays when breaking the behavior it names makes it fail, no other test fails for that same break on the same path and inputs, and a refactor that keeps behavior leaves it passing; or when the shape it pins is itself an external contract. Judge assertions one at a time, because one test can hold an assertion that earns its place beside several that repeat it. Remove tests of mocks, tests that only raise coverage, a test that only proves a failure stays absent after its mechanism was removed, and fixture rows that another row already covers.

A test and the guard, fallback, or option it exercises do not justify each other when the change added both. Decide the pair by whether a realistic input or a governing contract reaches that code, and remove both when none does.

Leave a test that already fails before your edit and report it. Never loosen a test so that a cleanup passes: a test that passed before a cleanup edit and fails after it shows that the edit changed behavior, so correct or revert the edit.

## Production code

Look for hand-written code that duplicates a language built-in, the standard library, the framework, an installed dependency, or a repository helper; derivable state, copied variants, dead code, and generality nothing uses; guards for states that cannot occur, blanket catches, and fallbacks or compatibility paths nothing needs; one-caller helpers, wrappers, and configuration toggles with no contract of their own; redundant caching, normalization, or conversion; repeated computation or I/O; special cases patched in outside the component that owns the behavior; type escapes; and debug prints, ad hoc logging, or timing probes left from an investigation.

A removal or restructuring needs evidence that supported behavior stays the same: callers, runtime data, the owning contract, or exhaustive control flow. Missing tests or documentation prove nothing.

- For structure the change itself adds, such as a hierarchy, wrapper, parameter no caller passes, or option nothing reads, a repository-wide search is caller evidence, because nothing outside can call it yet. It is not evidence against a capability the change delivers, such as a command, flag, or output the task, documentation, or tests present, even when that capability only delegates to an existing mechanism. For code that existed before the change or has been released, absent local callers are not evidence.
- Before replacing hand-written code with an existing mechanism, compare their input, output, side-effect, and error contracts from the mechanism's documentation or source, not from sample inputs. A difference on empty, invalid, or edge inputs makes the replacement a behavior change.
- When removing a guard, default, coercion, optional chain, or branch is safe only if runtime data matches the static types, check fixtures, samples, schema documentation, or adjacent parser tests first. Where data violates the type, keep the code and name the dirty-data source in a short comment.
- Keep a guard that costs a line or two and prevents an irreversible or expensive failure, even when its trigger is unlikely.

When a cheap check would settle a doubt, such as a search, a scratch test, or running the path, run it instead of reporting the doubt. Otherwise leave the code and report the observation that would settle it.

## Process

1. Find. A session that wrote the target tends to keep what it just wrote, because its reasons are still in context and read as justification. When this session wrote the target and subagents are available, have one that has not seen the session read the target with this file and return what it would remove or simplify, and why; skip this for a target of a few lines. Then list every comment and doc comment in scope with a search over the diff or the target, because reading the code and noticing them passes over the ones that look harmless, and give each one its reason to stay or remove it. Go through every documentation passage, test, and assertion in scope the same way. A subagent only reports; this session makes every edit.

2. Edit. Apply the accepted removals as one patch, then reread the result once for anything the edits themselves made redundant.

3. Validate. Run the cheapest relevant check the repository provides after the last edit; a check that never executes an edited production path does not validate that edit, so exercise the path or report the gap. For a file whose edits touch only comments, show that its code is unchanged by comparing tokens or the syntax tree before and after with comments removed, using the language's own tokenizer or parser, and review a file without one hunk by hunk. If the cleanup deleted comments or documentation, have the diff alone reviewed against the reasons to keep one, by a subagent that sees only the diff when one is available, and restore only what meets them. Do not call a failure pre-existing without evidence.

4. Report after the last edit, briefly: what was removed or rewritten, by kind; what was kept and the reason, grouped by reason, with how many comments were listed and how many remain, so the reader does not have to ask whether anything unnecessary is left; what was left for missing evidence, with the observation that would settle it; and the validation command and its result. When nothing in scope needed cleanup, say so.
