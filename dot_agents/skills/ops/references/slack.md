Sign in with `slackcli auth login-auto` outside the command sandbox. It opens a Chromium-family browser with its own profile. Renewals reuse that profile. If it shows Slack's sign-in page, ask the user to sign in there.

On HTTP 403, run `slackcli auth whoami --json` for the same workspace. If `status` is `ok`, report the original request's 403. For `auth_failed`, follow `error.fix`. For `unreachable` with `auth_type` set to `browser` and `error.http_status` 401 or 403, sign in again and retry. Otherwise report the identity check's error.

If every renewal prompts for sign-in, the browser may have closed before saving the profile. Stop any `login-auto` still waiting so it releases the profile. Ask the user to launch the same browser with `--user-data-dir` pointing to slackcli's profile (`~/.config/slackcli/browser-profile` by default), sign in and quit normally. Then run `login-auto` again.

```sh
slackcli conversations read --permalink="$url" --json | jq -c '{channel_id,message_count,has_more,next_oldest}, (.messages[] | {ts,thread_ts,user,text})'
slackcli search messages "$query" --limit=20 --json | jq -c '{total,page,pages}, (.matches[] | {permalink,user,ts,text})'
```

Read a supplied permalink directly; a reply link resolves to the parent. While the thread has more replies, pass `--oldest` with its `next_oldest`. Exit 0 with no output means the search found no matches. For complete results follow successive `--page` numbers through `pages`. Read the matching permalink's replies before attributing a decision to the thread.
