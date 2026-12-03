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

## Know the task and the destination

Drafting from notes permits selection and structure but keeps every question and decision the notes put to the reader. Polishing changes wording within the requested scope and keeps structure, detail and claim strength. When updating text the user has edited, keep their wording and deletions and change only what the update needs. When polishing or translating, apply the rest of this skill to wording only. When another agent writes or polishes the text for you, point it to this skill, and for Chinese to [references/chinese.md](references/chinese.md), rather than to samples of past text, which teach shape and length instead of these rules, and do not limit it to wording unless the text is the user's.

Read the artifact the text attaches to (the MR description and discussion, the issue, the thread above) and, when you can reach it, recent human-written text of the same kind at that destination. Match its language and phrasing, title format, use of headings, length, the terms kept in English, and how people open, close and address each other. Bot output, model-signed text and this session's drafts set no convention. On GitLab and GitHub the body's language does not follow those samples, and neither does a GitLab MR title's format: unless the user or a required template says otherwise, write GitLab bodies and comments in Chinese and GitHub's in English, and GitLab MR titles in English Title Case, led by the ticket key that the branch name carries, if any. With nothing to match and no required template, write prose rather than a standard skeleton such as `背景 / 改动 / 测试`, and titles in English. For Chinese, read [references/chinese.md](references/chinese.md) before composing or polishing unless it is already in context.

## Decide what the text says

When an unresolved fact changes the message, check it if you can, otherwise ask the user. Add no number, cause, position, test result, step, plan, commitment, performer or signature the material lacks: a plan stays a plan, and documented behavior is not an observed result. Keep identifiers, error text and numbers exact in every language, and paste material the notes give verbatim, such as a log or a stack dump, whole. Keep claim strength both ways: a guess, suggestion or estimate stays one, and a defect the material shows is reachable is stated as a defect, not a suggestion or a question.

Lead with the point the reader needs. In a short message, keep the context that makes the point or question understandable. Once the reader has enough to respond, stop. Keep details the user asked to retain. Cut openings that announce the message, narration of the author's process, discarded attempts, internal details the reader should not see, reasons they already know and a closing recap.

Do not replace an unfinished check with a disclaimer, a statement of what was not verified or what the tests do not cover, or steps for the reader to run: run it, or ask the user when you cannot, and tell the user what stayed unchecked. A known defect the change leaves in place goes in briefly as a known issue. Leave out what only explains the author's situation, such as why the reply is late, how long the bug took to find or why a check was not run; mention it to the user after the draft when the request allows notes.

For a discussion, say what prompted the idea and leave room for the other person’s view. Ask someone to choose, approve or take responsibility only when the writer actually needs that from them. Then give them what they need to answer. Describe the recipient’s own procedure only when they asked or the user directs it. In a review comment, state the problem and what it breaks; suggest an implementation only when the author asked, earlier replies did not resolve it, or the repository's existing approach explains the problem. Before a reply, work out what the person wants and cares about, then answer each point with the decision before the reason. When they ask whether the change caused something, check the code before the change and say first whether it already behaved that way.

MR and PR descriptions describe the final change against the target branch for the reviewer: why it is needed, what changes for its callers or users, other changes the reviewer will find in the diff, deliberate trade-offs and who agreed to them, linked to where they agreed, verification that tells the reviewer something, and what the reviewer must decide or the merge order. Omit routine checks that passed and sections such as 风险 or 审核重点 that the content does not fill. A change one sentence explains gets one sentence. Do not repeat in the body a ticket the title already carries, except a closing line such as `Closes #123`, which works from the description but not the title.

## Shape and wording

Use headings and lists only for parts a reader navigates separately, and sentences rather than labelled fields such as `**时间：**`. When the reader has a next step or a place to raise problems that the opening did not already give, close with it rather than stopping on the last fact.

In a familiar exchange, go straight to what the writer wants to say. Omit a generic greeting, title or group self-reference when the reader already knows who is speaking to whom. Keep names or pronouns where they identify whose experience, view or commitment is being expressed, and the courtesy the relationship calls for when asking someone a favor. Leave out emoji and stock phrases the exchange does not use, such as `Hope this helps` or `Happy to adjust`. In English, do not join clauses with em dashes.

Where Markdown renders, put each link on words the sentence needs anyway, the words that state what the target shows or name it: `the retry limit [drops to three after the first timeout](…)`, or `[the session cookie](…) carries the tenant ID`. A link the sentence could drop fails this, even in Markdown syntax: a source in parentheses such as `drops to three after the first timeout ([client.go](…))`, a link after a colon or after `see`, 见 or 详见, a trailing link list, a bare URL, an unlinked path such as `cache.ts` or `cache.ts:35`, or `L35`. When one statement rests on several sources, put each link on the part it supports. Before writing a sentence about a repository file or line the reader may open, build its link pinned to a commit SHA, so line anchors keep pointing at the intended lines. Leave references the platform itself links, such as `#123`, `!456`, `@name` and commit SHAs, as plain text. Link every occurrence of an identifier from another system to its target, because a platform integration can link its bare form to the wrong system and the text does not show when. When the reader cannot open a commit that holds the file, or the destination cannot render a link, name the file or function and what to look for; never invent a link.

For text the user will paste where Markdown may not render, such as a Slack or other chat message or a plain-text email, write paragraphs, simple lists and bare URLs, and do not rely on markup rendering.

## Before returning

Read the draft as a colleague who did not write it: rewrite every term they would not say and every sentence they would have to unpack, and check identifiers against the material. Return only the artifact; notes for the user follow it, and only when the request allows them.
