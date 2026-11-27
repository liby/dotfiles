Sign in with `sentry auth login`. Its approval page enables Authorize about a second after the first pointer movement or key press on the page, so hover over the button before clicking it.

Continue list and Explore responses with `--cursor "$nextCursor"` while `hasMore` is true.

```sh
sentry issue list "$org/$project" --query "$query" --period "$period" --json | jq -c 'del(.data), (.data[] | {id,shortId,title,status,count,userCount})'
sentry issue view "$issue" --json | jq -c '{id,shortId,title,status,firstSeen,lastSeen,culprit}'
sentry event list "$issue" --period "$period" --json | jq -r '["page",.hasMore,.nextCursor,(.errors // [] | tojson)], (.data[] | [.eventID,.dateCreated,.title]) | @tsv'
sentry event view "$org/$project" "$event_id" --json | jq -c '{eventID,groupID,dateCreated,title,culprit}'
```

Count events and affected users with `sentry explore`; the length of an event page is not a count.

```sh
sentry explore "$org/$project" --dataset errors --environment "$environment" --period "$period" -q "$query" -F 'count()' -F 'count_unique(user)' --json | jq -r '["page",.hasMore,.nextCursor], (.data[] | [.["count()"],.["count_unique(user)"]]) | @tsv'
```

Before a comment or resolution, read the issue to confirm organization and ID. Resolve when the user asked to resolve that issue. A comment is visible to the organization as soon as it posts, so preview the issue, sending identity and exact comment, and wait for approval unless the user supplied the exact text with an instruction to post it to this issue.

Comment with `sentry api "organizations/$org/issues/$id/comments/" -X POST --input "$json_file" --json | jq -r '.body.commentId'`, passing the approved text in the JSON string field `text`, then read back that ID and text on the issue:

```sh
sentry api "organizations/$org/issues/$id/comments/" --json | jq -c '(.pagination // {}), (.body[] | {commentId,text:.data.text,dateCreated})'
```

Resolve immediately with `sentry issue resolve "$org/$id"`, then verify the status with `--fresh`:

```sh
sentry issue view "$org/$id" --fresh --json | jq -r '[.id,.shortId,.status] | @tsv'
```
