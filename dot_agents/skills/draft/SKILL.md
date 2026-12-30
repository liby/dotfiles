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

This covers text meant for others, even when it is shown in chat first, not the conversation around it.

## Scope of the edit

- Translating, polishing or fixing the wording of the user's own prose keeps its structure, detail and strength of claims. When updating text the user edited, keep their wording and deletions and change only what the update needs.
- For a new text, or a rewrite of something an agent wrote, start from the facts and the exchange instead of the old draft, then check the old one for anything lost. Keep every question and decision the user put to the reader, and do not turn background or an agent's suggestion into a request in the user's name.
- When another agent writes, give it this file, the original material rather than your summary of it, and the names and corrections that apply. Check its text against the facts yourself.

## Match the destination

Read what the text attaches to and recent text that people wrote there, and match its language, length, headings, terms and tone. Bots, model-signed text and this session's drafts are not examples.

Whatever the samples do, unless the user or a required template says otherwise: GitLab bodies and comments are in Chinese, GitHub's in English, and GitLab MR titles are in English Title Case, led by the ticket key in the branch name if there is one. Without samples or a template, write prose, not a skeleton such as `背景 / 改动 / 测试`, and titles in English. Before writing Chinese, read [references/chinese.md](references/chinese.md).

## Facts

- Add no number, cause, test result, plan, promise or person the material lacks. A guess stays a guess, a plan stays a plan, and a defect the material shows can happen is stated as a defect, not as a question.
- Run a missing check, or ask the user, instead of writing a disclaimer, a list of what was not tested or steps for the reader to run. Tell the user what stayed unchecked. A known defect that the change leaves in place is mentioned briefly.
- Leave out what only explains the author's situation, such as why a reply is late.

## Content

Lead with what the reader needs. Something else stays only if the reader would misunderstand, decide differently or be stuck without it. Cut whole paragraphs before shortening sentences: announcements, recaps, the author's process, abandoned attempts and reasons the reader knows.

### Replies

Answer each open point, decision first. When asked whether a change caused something, check the earlier code and say first whether it already behaved that way. Ask for a choice or approval only when the writer needs it from that person. When someone offers help, say what you need from them and what you will do next. Leave out unrelated work.

### Review comments

If a comment would only repeat the thread or hand a decision back to its owner, recommend not sending it. If the approach itself is in doubt, send that and only the comments that stand whatever the answer, and tell the user which ones you held back. Say when the problem happens, what breaks and the cause if known, and take the selected line and any screenshot as seen. Drop measurements the reader does not need to recognize the problem, and do not explain their own work to them. Suggest an implementation only when the author asked, earlier replies did not settle it, or the repository's own way explains the problem. Never drop comments the user asked for or delete pending ones silently.

### MR and PR descriptions

Describe the final change against the target branch: the need, what changes for callers or users, side effects on shared code, real costs and trade-offs with a link to who agreed, and what the reviewer must decide. One sentence can be enough. Explain a constraint by what would break without it: “只更新改过的行，以免覆盖其他人刚填的内容。” Leave out passing checks, file lists, merge settings, how to read the commits and the ticket in the title, except for a closing line such as `Closes #123`. Evidence goes into the sentence about the behavior it shows, with both values when something was measured: “同一批文件，改动前有 8 个打不开，改动后还有 1 个打不开。”

## Form

- Headings and lists only for parts a reader looks up separately, and sentences rather than labelled fields such as `**时间：**`. No emoji, no stock phrases such as `Hope this helps`, and in English no em dashes between clauses. Between people who know each other, skip the greeting and introduction, but keep the courtesy a favor calls for.
- Where Markdown renders, a link sits on words the sentence needs anyway: `the retry limit [drops to three after the first timeout](…)`. Do not add sources in parentheses, after a colon or `见`, as a list at the end, as a bare URL or as an unlinked path such as `cache.ts:35`.
- Link repository files and lines at a commit SHA. Leave `#123`, `!456`, `@name` and SHAs plain where the platform links them, and link identifiers of other systems each time, because an integration can link the bare form to the wrong system. If the reader cannot open the target, name the file or function instead of inventing a link.
- For Slack, chat and plain-text email, write paragraphs, simple lists and bare URLs.

Read the result as a colleague who did not write it and rewrite what they would not say or would have to unpack. Return only the text, with notes to the user after it when the request allows them.
