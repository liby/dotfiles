```sh
slackcli conversations read --permalink="$url" --json | jq -c '{channel_id,message_count,has_more,next_oldest}, (.messages[] | {ts,thread_ts,user,text,reactions,files:[.files[]?.name],attachments:(.attachments|length)} | map_values(select(. != null and . != [] and . != 0)))'
slackcli search messages "$query" --limit=20 --json | jq -c '{total,page,pages}, (.matches[] | {permalink,user,ts,text})'
```

Read a thread with `conversations read` on its permalink: the one supplied, or a search match's, because a match omits reactions and the thread's other replies. A reply link resolves to the parent; while `has_more` is true, pass `next_oldest` as `--oldest`. Before attributing a decision to a thread or judging whether it still needs a reply, check every reply and who reacted to which message, and inspect files, attachments or blocks when the text alone is incomplete. Search exits 0 with no output when nothing matches; for complete results, follow `--page` through `pages`.

To find a channel or DM, use `slackcli conversations list --json`. Even a short or empty `.conversations` page can have a nonempty `.next_cursor`. Pass it to `--cursor` until you find the target or the cursor runs out.

With a user or bot token, `slackcli conversations unread --json` makes one `conversations.list` request for up to 1,000 conversations and keeps only those you belong to with a positive unread count. Slack often omits counts, and the command skips followed threads. Even “All caught up!” cannot rule out unreads. Read a conversation from `.unread_channels` with `slackcli conversations read "$id" --json`. The `--messages` option on `unread` requires browser authentication.

For a thread reply, run `slackcli messages send --permalink "$url" --message-file "$file"` with the parent message's link; a channel link posts to the channel instead. It sends the text unchanged, so encode a literal `&`, `<` or `>` as `&amp;`, `&lt;` or `&gt;`. A mention needs ID syntax such as `<@U123>`; a bare `@name` notifies nobody.
