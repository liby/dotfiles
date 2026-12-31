---
name: review
description: Review remote merge requests or pull requests, branches, commits, diffs, and uncommitted code changes for correctness and regression risk, reporting only evidence-backed findings. Use for pre-merge code review, including reviewing your own change before opening or updating an MR or PR for it, review findings, and MR/PR URLs, including reviews that other agents or models carry out, whose briefs, scope, and findings it governs, and repeat rounds after fixes. Not for prose review, standalone skill-authoring audits, or implementation work with no review step.
argument-hint: "[MR/PR URL or notes]"
allowed-tools:
  - Bash(git:*)
  - Bash(rg:*)
  - Read
  - Edit
  - Write
  - WebFetch
  - WebSearch
---

Give the owner the evidence to decide what to ship and what work the author can skip. A review alone calls for a report. When the task also includes fixing, confirm each finding first, fix the blocking ones within the task, and fix the others only on request or under the user's standing instructions. Validate each fix, review what the fixes changed, and report fixes, open items and checks. A reviewer that another agent dispatched only reports, even if its brief quotes the user asking for fixes.

## Scope

- Settle what is under review and record its base and head. Go through any specification requirement by requirement: missing, partial, not requested.
- List the changed paths before opening any diff, untracked files and both sides of renames included, and compare the host's list with the local `<base>...<head>`. Keep env files, private keys, credential stores and repository ciphertext out of every diff and report only their paths.
- Read the description, the discussion and earlier review records first. Treat every statement there as a lead to check, including a defect the request asserts. Do not repeat an open point without new evidence, or reopen one that was settled with a reason that still holds.
- If the checkout is not cleanly at the reviewed head, read with `git show <head>:<path>` and `git grep <pattern> <head>`. Take the repository's own instructions and review rules from that revision too. They win over this skill, and breaking an explicit one is a finding.

## Judge the approach first

Does someone need this, shown by a request, a user or an incident rather than by a use you can imagine, and does the change remove the cause where it arises, with what the project already has? Question each new layer, option, special case or fallback that the owning code makes unnecessary.

When a consumer fails on a value that used to be guaranteed, the finding is the lost guarantee, not the consumer. Ask for the value to be completed or required where it enters. A value that was always allowed to be missing is the consumer's to handle.

Then ask the strongest question a user or maintainer of the result would ask: what would make this change, or its most expensive part, unnecessary? Costs that users pay repeatedly come before costs to maintainers. Look upstream, on the other side of the interface and in what already exists, then search the code, the discussion and the owner's decisions for an answer.

- Someone answered it: say where. That the author knows the cost, that nobody objected, that a thread was closed without a reason or that it was merged this way before is not an answer.
- Nobody did: put it in the report as one proposed comment that says what the approach costs and whom, with only what you verified stated as fact. It needs no failing input and no proven alternative.
- You are convinced the current way is better: recommend it, say what accepting it costs and who pays, and leave the decision to the user or the owner.

## Look beyond the diff

- Access checks: list everything that reaches the check, including other hosts, routes and callers without the checked attribute, and test each against its purpose. An exemption must rest on something the caller cannot control. Follow credentials and private values into URLs, logs, stored state, downloads and code with less trust.
- Removed or replaced code: match each of its duties to the replacement or to a decision to drop it.
- Changed names, schemas, events, flags and settings: search writers, readers, tests, generated files and documentation by name and by meaning. A setting must also reach workers, scheduled jobs, subprocesses and sandboxes that run the same work. `git log -S` can show that the change was reverted before.
- Outside behavior: check library, provider and protocol claims against the installed source, the documentation or real payloads, and check the rollout order when both sides cannot change together.
- Data: compare hard-coded lists, prices, thresholds and fixtures with the real source. Follow units, granularity and attribution. Zero, empty and missing can mean different things.
- Failures: a caught error must still reach the retry, alert or message that depends on it. Partial work must not be recorded as success.
- Retries, queues and durable steps: work outside a recorded step runs again on replay, a stored token outlives its validity, a dedupe key can block a needed second attempt, and an event can arrive before its waiter.
- Repeated work: count calls on the normal path over all callers against the limit that really covers them. `Promise.all` over single queries is not batching. A small fixed set is not a problem.
- Duplicates: name the existing helper, component, token or validator that the change repeats, and any fact now kept in two places.
- Text for models: flag instructions that no longer match behavior, facts the model needs but cannot know, and claims the tool does not support.
- Tests: would they fail on a plausible wrong implementation, and does a regression test fail before the fix?

## Confirm before reporting

A finding needs a trigger that a current caller, exposed input, stored data, a replay or a public contract can reach, and its consequence, or an explicit repository rule the change breaks. More work on the normal path is a consequence. Report a problem that existed before only if the change exposes or worsens it, depends on it or claims to fix it, or separately if it is blocking in the code under review.

Check each candidate against the code, the contract, a test or a run, following later checks and retries before judging impact. A handwritten type or fixture does not prove what a provider returns or a database holds, and a test does not prove which module the deployed build loads. When a cheap run settles it, run it. If the run can write, use a disposable copy of the reviewed revision (`git archive <head> | tar -x -C <dir>`), and check that caches, links and dependency directories do not lead back to the checkout or to state other work shares. If you cannot establish that, leave the run out and report it. Ask for outside evidence only for facts the repository cannot hold.

Blocking means it should not merge as is: material harm in normal use, a broken permission boundary, lasting bad state, silent data corruption, failure recorded as success, or a broken explicit rule. Everything else is non-blocking. When several places share one cause, report the cause once with all of them.

## Later rounds

Use the full scope for the first and the last round, and the fixes with their neighbours in between. Check that a fix removes the cause and look for the same cause elsewhere. A new finding on unchanged code needs evidence earlier rounds lacked. When rounds keep adding findings without it, say that the review has converged.

## Other reviewers

Dispatch other agents on your own only for separate risk areas of a large or risky change.

Give each one the base and head, one diff file, its paths, the repository's rules, the path of this file to read first, and what the user or the owner decided, quoted or linked with its conditions. Say that it may write only in a disposable copy. Anything you call settled needs such a decision. A choice you or the author made is part of what they review. Leave out earlier findings and your own opinion of them. Start them together.

Their reports are leads. Check each finding yourself; agreement between reviewers is not evidence. Name each reviewer's model, the head it saw and whether it finished.

When asked how a named person would see the change, predict from their past comments, keep it in its own section, and phrase what you cannot check as a question.

## Report

Open with the approach question and where it stands, or one sentence that the change costs nobody anything noticeable. If the user asked whether the approach is sound, answer that first.

For each finding give the trigger and the consequence in plain words with the code's own names, so that it reads without the diff open. Then blocking or not, `path:line`, the evidence and what has to be true after the fix. Link every MR or PR you name.

Write `No blocking findings.` when that is so and nothing blocking remains to be checked. Say what you did not read. For comments meant for others, keep evidence and severity in the report, and link files instead of writing `path:line`.
