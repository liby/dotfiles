---
name: write-skill
description: Create, edit, audit, or advise on agent skills and reusable agent instructions (SKILL.md and bundled files, AGENTS.md/CLAUDE.md, rules, output styles, and agent prompts), including examples and explanatory prose within them. Use for writing or rewriting them, fixing routing or wording, slimming, splitting or merging, and judging whether one needs changes, why it led an agent to act as it did, or where an instruction belongs. Read before editing, advising on a change, or starting or resuming an evaluation of these instructions. It governs what to keep and when to stop a trial batch, even for small or fully specified subtasks. Not for application code, code comments, ordinary project documentation, messages or documents for people, harness settings files, installing skills or explaining how runtimes store or load them, running an unchanged skill, or deletion without redesign or replacement.
allowed-tools:
  - Bash(git:*)
  - Bash(rg:*)
  - Read
  - Edit
  - Write
  - WebFetch
  - WebSearch
---

An instruction is worth its place when a capable agent would act wrongly without it: a fact about this environment, a convention the user settled, a trap the tool's help does not show, or a limit on a risky step. Everything else costs attention in every session that loads it.

## Decide what stays

Judge each sentence on its own, old text by the same test as new text. Name the realistic task where leaving it out leads to a wrong action or a long search. If you cannot name one, delete it.

Delete or replace without a trial:

- a statement the installed tool, the code or the user's later decision contradicts
- a workaround whose cause is gone
- a second copy of a rule another loaded file owns
- general good practice, and steps the agent takes anyway
- history, evidence and reasons that would not change what the reader does

That nobody has proven a sentence useless, or a rewrite better, is no reason to keep the old text. Git keeps it, and real use shows whether it is missed. Two kinds need more before they go: a limit on an irreversible or outward-facing action, whose failure is rare and expensive, so ask the user before weakening one; and a rule that was deleted once and restored, so read why it came back.

Add a rule only for something that went wrong or a fact the agent cannot know. First search the global instructions and sibling skills for an owner of the same trigger and correct its sentence there. One correction in one repository belongs to that repository.

A rule that was loaded and still ignored is a defect in the rule. Look for a conflicting instruction, then for distance: the rule may sit far from the step it governs, or state a principle where the step needs an action. If stating the right action in a message just before that step does not help either, wording cannot fix it. Change what the step reads, or check its result with a script or hook.

## Decide where it goes

Use the narrowest place that is loaded before the action it governs:

- global `AGENTS.md` or `CLAUDE.md`: needed in most tasks, before any file or skill is opened
- a project file or path rule: needed only in that repository or for those paths
- `SKILL.md`: needed on every use of that capability
- one level of `references/`: a branch most uses skip, with the condition for opening it stated in `SKILL.md` before the branch starts
- a script, hook, permission or test: anything a program can check or do the same way each time

Edit the owning source, not an installed copy, and reread it just before a full rewrite so that the user's own edits survive. Keep the limit on a risky step beside that step. After a rename, merge or removal, search the sibling skills for pointers to the old name.

## Write the description

The description decides whether the agent opens the skill, so it holds the triggers: what the skill does, then the tasks, artifacts or products that call for it, including when the task is one step of other work. Take the wording from real requests. When a request was missed, name the kind of task, not that request's words. Add `Not for…` only where a neighbouring task would otherwise pick this skill. Keep it within 1,024 characters, because Codex cuts it there.

Metadata that agents get wrong:

- `disable-model-invocation: true` also stops other skills from loading this one, and Claude Code accepts the user's `/name` only in a submitted prompt, not in a queued message or a file. Pi hides such a skill from the model and keeps `/skill:name`. Codex ignores the field: set `policy.allow_implicit_invocation: false` in the skill's `agents/openai.yaml`.
- `allowed-tools` pre-approves tools for the turn. It restricts nothing and authorizes nothing. Name concrete commands such as `Bash(git:*)`; auto mode drops bare `Bash`, `PowerShell`, `Agent` and `Monitor`, and wildcarded interpreters, shells and package-manager `run`.
- `user-invocable: false` hides the skill from the user, not from the model.
- `context: fork` suits a long task with its own result, not reference knowledge.

Check other fields in the [Claude Code reference](https://code.claude.com/docs/en/skills#frontmatter-reference); other runtimes may ignore them.

## Write the body

Write to a capable colleague who does not know this environment. State the condition, the action and its limit in plain sentences, in the order the work happens, and say when a step is done. Give the reason where it helps the reader handle a case the rule did not foresee. Emphasis, capitals and lists of synonyms do not make a rule stronger.

Use an example only to show a shape or a boundary the sentence leaves unclear, and make it obey the rest of the text. Give an optional part of an output a way to be absent, or agents invent content for it.

Copy exact identifiers the agent must type. Point to the source of counts, versions and lists that change. Keep names of private people, hosts, clients and projects out of shared skills. Link bundled files relative to `SKILL.md`, and take temporary paths from the runtime.

## Check the change

Read [Evaluate a change](references/evaluation.md) before running trials, or before accepting a change to a description, to global instructions, or to a rule meant to alter behavior. For anything else, check the commands you mention against the installed tool, run the repository's own checks, and reread the whole file once as its reader: merge what now repeats, and remove what the edit made stale.
