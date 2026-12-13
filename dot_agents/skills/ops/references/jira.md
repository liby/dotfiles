Sign in with `twg login` in an interactive terminal with text output; without a terminal it cannot prompt for the browser sign-in.

Create a ticket about a Sentry issue from Sentry, as the [Sentry reference](sentry.md) describes, so the two stay linked.

`twg jira workitem comment create` reads `--body` as HTML unless given `--body-format markdown` or `plain`, and on a Jira Service Management request a comment without `--internal` is visible to everyone who can view the request in its portal, such as the reporter and participants, while `--internal` keeps it to the service project's team.

Read a ticket and its discussion together. Omit `--comments` when you only need the ticket fields.

```sh
twg jira workitem get "$key" --comments -o json | jq -c '(.warnings[]? | {warning:.}), (.data[] | .key as $key | {key,summary,status:.status.name,resolution:.resolution.name,description}, (.comments[]? | {key:$key,id,created,author:.author.displayName,body} + ({internal:(.jsdPublic == false),visibility:.visibility.value} | map_values(select(. != null and . != false)))))'
```

For several tickets, pass their keys to one `get`. Read successful tickets from `.data.items[].data` and keep failed items and `.data.summary` when reporting coverage.

Use `search` for a symptom or title fragment and `query` for JQL conditions, ordering or a time window. For an exact count, sum the issues returned across pages. Pass `.pageInfo.nextCursor` with `--after` while `.pageInfo.hasNextPage` is true.

```sh
rows='[ "page", (.data.issues | length), (.pageInfo.hasNextPage // false), .pageInfo.nextCursor, (.warnings // [] | join(" ")) ], (.data.issues[] | [.key,.summary,.status.name,.created,.updated]) | @tsv'
twg jira workitem search "$text" --limit 20 -o json | jq -r "$rows"
twg jira workitem query --jql "$jql" --fields summary,status,created,updated --limit 50 -o json | jq -r "$rows"
```
