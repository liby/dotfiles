---
name: draft
description: "Write or revise text that other people will read: MR/PR titles and descriptions, issues, review comments, replies, closing comments, emails, support tickets, chat messages, and questions. It carries the user's conventions for such text, which a capable model does not already know, so use it even for short or routine text and when the text is one step of other work: opening or updating an MR or PR, commenting on or closing an issue, or answering a thread, including after the user only approves or says to continue. Not for the assistant's own chat, code comments, commit messages, or agent instructions."
allowed-tools:
  - Read
  - Bash(git log:*)
  - Bash(glab mr list:*)
  - Bash(glab mr view:*)
  - Bash(gh pr list:*)
  - Bash(gh pr view:*)
---

This skill governs the outbound artifact, even when it is shown in chat, not the conversation around it.

## Set the edit scope

Honor the user's limits first. For translation, wording-only requests and polishing the user's prose, keep structure, detail and claim strength. Apply the rest to wording only. When updating text the user edited, keep their wording and deletions and change only what the update needs.

For a new draft or a rewrite, including polishing an agent's draft, start from the facts and the exchange. Write what you would send if you had never seen the draft. Then check it against the original for omissions. Preserve the user's edits even inside agent prose, every requested detail and every question or decision the user put to the reader. Do not turn background facts or an agent's suggestions into requests on the user's behalf.

If another agent writes or edits for you, identify the author and the edit scope. Point it to this skill and for Chinese to [references/chinese.md](references/chinese.md). When it can see the original material, refer to that material directly and leave the facts there. Repeating them under labels such as “confirmed locally” can change their meaning. Otherwise give it the necessary evidence, keeping the basis of each claim separate. Supply the exact names or corrections from your instructions that apply here. Skip past writing samples and unrelated glossary entries. Check the response against the original facts and names yourself before showing it to the user.

## Match the destination

Read the artifact the text attaches to (the MR description and discussion, the issue, the thread above) and, when you can reach it, recent human-written text of the same kind at that destination. Match its language and phrasing, title format, use of headings, length, the terms kept in English, and how people open, close and address each other. Bot output, model-signed text and this session's drafts set no convention. On GitLab and GitHub the body's language does not follow those samples, and neither does a GitLab MR title's format: unless the user or a required template says otherwise, write GitLab bodies and comments in Chinese and GitHub's in English, and GitLab MR titles in English Title Case, led by the ticket key that the branch name carries, if any. With nothing to match and no required template, write prose rather than a standard skeleton such as `背景 / 改动 / 测试`, and titles in English. For Chinese, read [references/chinese.md](references/chinese.md) before composing or polishing unless it is already in context.

## Keep the facts intact

When an unresolved fact changes the message, check it if you can, otherwise ask the user. Add no number, cause, position, test result, step, plan, commitment, performer or signature the material lacks: a plan stays a plan, and documented behavior is not an observed result. Keep identifiers, error text and numbers exact in every language, and paste material the notes give verbatim, such as a log or a stack dump, whole. Keep claim strength both ways: a guess, suggestion or estimate stays one, and a defect the material shows is reachable is stated as a defect, not a suggestion or a question.

Do not replace an unfinished check with a disclaimer, a statement of what was not verified or what the tests do not cover, or steps for the reader to run: run it, or ask the user when you cannot, and tell the user what stayed unchecked. A known defect the change leaves in place goes in briefly as a known issue. Leave out what only explains the author's situation, such as why the reply is late, how long the bug took to find or why a check was not run; mention it to the user after the draft when the request allows notes.

## Choose what to send

Lead with the point the reader needs. Leave the rest in your working notes until you can say what the reader would misunderstand, decide differently or be unable to do without it. Cut whole paragraphs on that basis before shortening sentences. Omit opening announcements, a closing recap, the author's process, discarded attempts, internal details and reasons the reader already knows.

### Replies and messages

Answer each open point, decision first. When asked whether a change caused something, check the earlier code and say first whether it already behaved that way. For a discussion, explain what prompted the idea and leave room for the other person's view. Ask for a choice, approval or commitment only when the writer needs it from that person.

In a short exchange, give enough context to respond and stop. When someone offers help, say what you need from them and what you will do next if already decided. Leave out separate work that has no bearing on their answer. Explain their procedure only if they asked or the user directs it.

### Review comments

When choosing comments, first ask what each one contributes. If a reply would only repeat the thread or hand the decision back to the person already making it, recommend no reply and stop. If the proposal itself is in question, raise that before suggestions that depend on accepting it. Keep independent concerns. Account for omissions when the user is choosing among findings. Never silently drop requested comments or delete pending work.

Treat the selected line and any attached screenshot as shared context. State when the problem happens, what breaks and the cause if known. For a visible defect give the extent in terms the reader can see. Drop raw measurements and unaffected examples once the reader can identify the problem. Keep numbers that define when it happens or resolve a disputed point. Suggest an implementation only if the author asked, earlier replies did not resolve it or the repository's existing approach explains the problem.

### MR and PR descriptions

Describe the final change against the target branch. Explain the need and what changes for callers or users. Check the diff for other effects, especially on shared code. Preserve significant costs, failure behavior, deliberate trade-offs and who agreed to them, linking to the agreement. Distinguish merge dependencies from release requirements. Include what the reviewer must decide.

Explain a constraint in terms of what would break without it. For example, “只更新改过的行，以免覆盖其他人刚填的内容。” Delete the history of earlier attempts. Leave out routine merge settings, instructions on how to read the commits and inventories of files or fields. One sentence may be enough. Do not repeat a ticket from the title except for a closing line such as `Closes #123` that works only in the description.

Remove the test report, including lists of passing checks. Put evidence that changes the assessment in the sentence about the behavior it demonstrates. For a measured comparison under the same conditions, use both observations with their values, units and limits in place of a general claim. “同一批文件，改动前有 8 个打不开，改动后还有 1 个打不开。” Keep the condition that matters to users. Strip out how the test was set up, down to the names and values used to create sample inputs. Skip sections left empty.

## Shape and wording

Use headings and lists only for parts a reader navigates separately, and sentences rather than labelled fields such as `**时间：**`. When the reader has a next step or a place to raise problems that the opening did not already give, close with it rather than stopping on the last fact.

In a familiar exchange, go straight to what the writer wants to say. Omit a generic greeting, title or group self-reference when the reader already knows who is speaking to whom. Keep names or pronouns where they identify whose experience, view or commitment is being expressed, and the courtesy the relationship calls for when asking someone a favor. Leave out emoji and stock phrases the exchange does not use, such as `Hope this helps` or `Happy to adjust`. In English, do not join clauses with em dashes.

Where Markdown renders, put each link on words the sentence needs anyway, the words that state what the target shows or name it: `the retry limit [drops to three after the first timeout](…)`, or `[the session cookie](…) carries the tenant ID`. A link the sentence could drop fails this, even in Markdown syntax: a source in parentheses such as `drops to three after the first timeout ([client.go](…))`, a link after a colon or after `see`, 见 or 详见, a trailing link list, a bare URL, an unlinked path such as `cache.ts` or `cache.ts:35`, or `L35`. When one statement rests on several sources, put each link on the part it supports. Before writing a sentence about a repository file or line the reader may open, build its link pinned to a commit SHA, so line anchors keep pointing at the intended lines. Leave references the platform itself links, such as `#123`, `!456`, `@name` and commit SHAs, as plain text. Link every occurrence of an identifier from another system to its target, because a platform integration can link its bare form to the wrong system and the text does not show when. When the reader cannot open a commit that holds the file, or the destination cannot render a link, name the file or function and what to look for; never invent a link.

For text the user will paste where Markdown may not render, such as a Slack or other chat message or a plain-text email, write paragraphs, simple lists and bare URLs, and do not rely on markup rendering.

## Before returning

Read the draft as a colleague who did not write it: rewrite every term they would not say and every sentence they would have to unpack, and check identifiers against the material. Return only the artifact; notes for the user follow it, and only when the request allows them.
