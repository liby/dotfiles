Sign in with `sentry auth login`. Its approval page enables Authorize about a second after the first pointer movement or key press on the page, so hover over the button before clicking it.

Use `sentry issue list "$org/"` for all projects in an organization. Without the trailing slash, the CLI searches for a project first.

For free-text alternatives or filters on different keys, `issue list` rejects `OR`. Run separate queries and deduplicate by issue ID before counting.

When only the issue count matters, `issue list --json --limit 1000 --fields id` can fetch several API pages per call. Use `jq -c 'del(.data) + {issuesThisCall:(.data | length)}'` to keep the continuation and errors alongside the count.

While `hasMore` is true, repeat the same query with `--cursor next` for `issue list`. For event lists and Explore, pass the returned `nextCursor` with `--cursor`.

```sh
sentry issue list "$org/$project" --query "$query" --period "$period" --json | jq -c 'del(.data), (.data[] | {id,shortId,title,status,count,userCount})'
sentry issue view "$issue" --json | jq -c '{id,shortId,title,status,firstSeen,lastSeen,culprit}'
sentry event list "$issue" --period "$period" --json | jq -r '["page",.hasMore,.nextCursor,(.errors // [] | tojson)], (.data[] | [.eventID,.dateCreated,.title]) | @tsv'
sentry event view "$org/$project" "$event_id" --json | jq -c '{eventID,groupID,dateCreated,title,culprit}'
```

The `event view` projection identifies the event. For the exception itself, select `.entries[]? | select(.type == "exception") | .data.values[]` and read `.stacktrace.frames` as needed; breadcrumbs and the request are sibling entries, and `tags` and `contexts` are top-level fields.

Count events and affected users with `sentry explore`. For a multi-page export of individual events, include `-F id --sort id` for a stable order.

```sh
sentry explore "$org/$project" --dataset errors --environment "$environment" --period "$period" -q "$query" -F 'count()' -F 'count_unique(user)' --json | jq -r '["page",.hasMore,.nextCursor], (.data[] | [.["count()"],.["count_unique(user)"]]) | @tsv'
```

When a merge request that fixes a Sentry issue merges, or you conclude that an issue is not worth fixing for now, the report that says so also proposes the issue's status change with its comment, rather than leaving it for the user to ask: resolve a fixed issue, or a one-off error that has stopped, with `--in @next` while the fix is not yet deployed; archive one left for now until escalating; merge duplicates into one issue first. Once the user approves both, do both without asking again; when they approved a status change from a message that did not show its comment, make the change and put the comment draft in the report without asking about it; when the user has already told you to resolve or archive that issue, change its status and preview the comment as below.

Before a comment or status change, read the issue to confirm organization and ID. The comment tells a later reader why the issue has that status, in a sentence or two: the fix, linked to its merge request, or why it is left for now and what would bring it back, linked to the discussion that decided it. It does not restate the error the issue already shows, and an archive says the issue is not fixed for now rather than never. A comment is visible to the organization as soon as it posts, so preview the issue, sending identity and exact comment, and wait for approval unless the user supplied the exact text with an instruction to post it to this issue.

Comment with `sentry api "organizations/$org/issues/$id/comments/" -X POST --input "$json_file" --json`, passing the approved text in the JSON string field `text`. On success, verify the returned `.body.commentId` and the approved text on the issue:

```sh
sentry api "organizations/$org/issues/$id/comments/" --json | jq -c 'if .status < 300 then .body |= map({commentId,text:.data.text,dateCreated}) else . end'
```

Resolve with `sentry issue resolve "$org/$id"` or archive with `sentry issue archive "$org/$id" --until escalating`; without `--until` it archives forever. Then verify the status with `--fresh`:

```sh
sentry issue view "$org/$id" --fresh --json | jq -r '[.id,.shortId,.status,.substatus] | @tsv'
```

Create the Jira ticket for an issue through Sentry's Jira integration rather than in Jira, so the two link both ways; a branch and merge request named with its key then link the code too. Reuse a ticket already in the issue's `externalIssues`; a failed or ambiguous lookup does not show that none exists. Otherwise read the integration's creation form, whose defaults are what Sentry's Create Jira Issue button fills in: the exception message as the title, and a description that links back to the issue above its stack trace:

```sh
sentry api "organizations/$org/issues/$id/integrations/" --json | jq -c 'if .status < 300 then .body[] | {id,provider:.provider.key,externalIssues:[.externalIssues[]? | {key,url}]} else . end'
sentry api "organizations/$org/issues/$id/integrations/$integration_id/?action=create" --json | jq -c 'if .status < 300 then .body.createIssueConfig[] | select(.default != null or .required) | {name,label,required,default} else . end'
```

The ticket is for the people who track the work; the linked issue keeps the events and stack trace, and the merge request carries the investigation, cause and fix. Title it with the failure as its users or operators meet it, not the exception message, which can carry customer identifiers, or internal function and step names. Below the prefilled link, replace the stack trace with a sentence or two on what was observed to go wrong and what it affected, and leave out the cause, the fix and anything not yet established, even when the ticket is filed after the fix. Preview the project, title and description and wait for approval, then create it with `-X POST` on the form's path without the query, passing the field names and values as the JSON `--input`; `PUT` on that path links an existing ticket instead. Confirm the new key in the issue's `externalIssues`. When the fix has already merged without a ticket, the same preview can propose moving the new ticket to the done status with `twg jira workitem transition` and putting its key at the start of the merge request title.
