Sign in with `slackcli auth login-auto` outside the command sandbox. It opens a Chromium-family browser with its own profile, not the user's or your browser, and later runs reuse that profile's sign-in. When a command fails with `error.code` `auth_failed`, run `slackcli auth login-auto --headless --workspace-url "$workspace_url"` outside the command sandbox and retry. If headless renewal fails, run it without `--headless`, and ask the user to sign in only when Slack's sign-in page shows.

```sh
slackcli conversations read --permalink="$url" --json | jq -c '{channel_id,message_count,has_more,next_oldest}, (.messages[] | {ts,thread_ts,user,text,reactions,files:[.files[]?.name],attachments:(.attachments|length)} | map_values(select(. != null and . != [] and . != 0)))'
slackcli search messages "$query" --limit=20 --json | jq -c '{total,page,pages}, (.matches[] | {permalink,user,ts,text})'
```

Read a supplied permalink directly; a reply link resolves to the parent. While the thread has more replies, pass `--oldest` with its `next_oldest`. Exit 0 with no output means the search found no matches. For complete results follow successive `--page` numbers through `pages`. Before attributing a decision to a thread or deciding that it still needs a reply, read all its replies and check who reacted to which message; inspect files, attachments or blocks when the text alone is incomplete.

For a thread reply, run `slackcli messages send --permalink "$url" --message-file "$file"` with the parent message's link; a channel link posts to the channel instead. It sends the text unchanged, so encode a literal `&`, `<` or `>` as `&amp;`, `&lt;` or `&gt;`. A mention needs ID syntax such as `<@U123>`; a bare `@name` notifies nobody.
