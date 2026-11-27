Sign in with `twg login` in an interactive terminal with text output; without a terminal it cannot prompt for the browser sign-in.

Read a ticket, adding `--comments` for its discussion:

```sh
twg jira workitem get "$key" -o json | jq -c '(.warnings[]? | {warning:.}), (.data[] | {key,summary,status:.status.name,description})'
twg jira workitem get "$key" --comments -o json | jq -c '(.warnings[]? | {warning:.}), (.data[] | .key as $key | .comments[] | {key:$key,id,created,author:.author.displayName,body})'
```

Use `search` for a symptom or title fragment and `query` for JQL conditions, ordering or a time window. Pass the next cursor with `--after`.

```sh
rows='[ "page", .data.total, .pageInfo.hasNextPage, .pageInfo.nextCursor, (.warnings // [] | join(" ")) ], (.data.issues[] | [.key,.summary,.status.name,.created,.updated]) | @tsv'
twg jira workitem search "$text" --limit 20 -o json | jq -r "$rows"
twg jira workitem query --jql "$jql" --fields summary,status,created,updated --limit 50 -o json | jq -r "$rows"
```
