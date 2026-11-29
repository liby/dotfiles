Sign in with `slackcli auth login-auto`, outside the command sandbox. It signs in through a browser of its own: it launches a Chromium-family browser with a dedicated slackcli profile and reads the session from that browser, so it prints no URL to approve elsewhere. The profile stays signed in, so a renewal usually completes without anyone; when its window shows Slack's sign-in page, ask the user to sign in there. An expired session fails every call with `Slack API error: HTTP error! status: 403`, and so does missing access, so on a 403 run `slackcli auth whoami`: sign in again when it reports failed authentication, and report missing access when it reports the credentials verified.

```sh
slackcli conversations read --permalink="$url" --json | jq -c '{channel_id,message_count,has_more,next_oldest}, (.messages[] | {ts,thread_ts,user,text})'
slackcli search messages "$query" --limit=20 --json | jq -sc 'if length==0 then {matches_on_page:0} else .[] | {total,page,pages}, (.matches[] | {permalink,user,ts,text}) end'
```

Read a supplied permalink directly; a reply link resolves to the parent. While the thread has more replies, pass `--oldest` with its `next_oldest`. A successful empty search emits no JSON. For complete results follow successive `--page` numbers through `pages`. Read the matching permalink's replies before attributing a decision to the thread.
