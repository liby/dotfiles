# Evaluate a change

Trials catch damage before a change ships. Real use shows whether it helped. A trial round that cannot change what you will do next is not worth running.

## What a result decides

| Change | Before it ships | Ship when |
| --- | --- | --- |
| Correct or add a fact the tool can confirm, remove a duplicate or something stale | check it against its source | it is correct |
| Delete, shorten, rewrite or move text | run the saved cases that exercise it on both versions | none gets worse because of the change |
| Add a rule, or sharpen one that failed | turn the failure into a case and see the current text fail it | the new text passes it and nothing else gets worse |

- Equal results are enough to ship a deletion or a rewrite that is shorter, clearer or more accurate. They are not enough to add text: if the current text already passes, leave the addition out.
- Before you call a case worse, read both transcripts and run that case about ten more times on each side. Three runs differ by chance.
- When one clause causes the damage, fix or restore that clause and rerun its case. Do not discard the whole change, and do not move the bar.
- Two or three wordings that fail the same case mean that wording is not the problem. Change the input or add a check, or tell the user what stays unsolved.
- A case that never uses the changed text says nothing about it. For text no case exercises, decide by reading and say so in the commit. If a failure keeps coming back in real work but no case reproduces it, offer the user the smallest change with a review date and the condition for reverting it.

## Cases

Keep 20 to 50 in total, outside public repositories. Each is a short request in the user's own style, a small invented fixture, and a check.

- Take them from work that went wrong and was corrected, and from work that went right and must stay so. Every new correction of an agent becomes a case. At 50, replace the one that tells you least.
- A failure that came late in a long session may pass in a short case with either text. Replay from that point, or decide by reading and watch real use.
- Check the result with a program where possible: a file, the Git state, a command that must or must not run. Use a model judge for prose only, with concrete conditions for pass and fail, and read a few of its verdicts.
- Pair a case for acting with one for not acting: asked to fix and asked only to explain, a request that needs the skill and a neighbour that does not.
- The request must not ask for the behavior being tested. Do not put the case's own words into the instruction.
- Run new cases once with no instructions at all. A case that passes there tests the model, so it says the text it covers may be unnecessary.

## Running them

Look for the project's own runner first. For Claude Code, `claude plugin eval` runs cases on the user's sign-in in a fresh home directory with no user settings, instructions, skills or servers, and hides the cases from the agent.

Use the model and effort the instructions run under, three runs each side at the same time, and the other runtimes only for text that is specific to them or for a rule whose failure is costly. In other runtimes, let the client reuse its own sign-in, and if it does not start, find what the isolation blocked before asking the user to sign in. Replace a tool that could reach a real account, message or service with a stub. If a run touched real state, or read the cases, discard it and fix that first.

Count a run that broke for outside reasons as missing, not as a failure.

## After it ships

Note in the commit what was tested and what was not. When the failure a deleted sentence covered happens in real work, restore that sentence and add the case. When a new model becomes the main one, run the saved cases with no instructions and with the current ones, and delete what the model no longer needs.
