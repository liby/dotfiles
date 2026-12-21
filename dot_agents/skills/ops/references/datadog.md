Sign in with `pup auth login`.

Request raw API JSON with `--output json --no-envelope`. Count with `logs aggregate`: a `logs search` page holds sample records, not a count.

Without `--storage` or `--index`, pup tries Flex first and warns on stderr before retrying on indexed logs if Flex is unavailable. `--index` alone searches indexed logs only. `--storage flex` and `--storage online-archives` query the specified tier without fallback. `--storage` is an option of `logs search` and `logs aggregate`, placed after the subcommand.

When choosing storage for repeated queries, check the current indexes once with `pup --read-only --output json --no-envelope api v1/logs/config/indexes | jq -c '.indexes[] | {name,filter,num_retention_days,num_flex_logs_retention_days}'`. If every index the query could match reports `num_flex_logs_retention_days` of `0`, pass `--storage indexes` after `logs search` or `logs aggregate` to skip the Flex request. Otherwise keep the default, including when settings are unavailable.

```sh
pup --read-only --output json --no-envelope logs search --query "$query" --from "$start" --to "$end" --limit 25 | jq -c '{page:.meta.page,status:.meta.status,warnings:.meta.warnings}, (.data[] | {id,time:.attributes.timestamp,service:.attributes.service,message:.attributes.message})'
pup --read-only --output json --no-envelope logs aggregate --query "$query" --from "$start" --to "$end" --compute 'count,percentile(@duration, 95)' | jq -c '{page:.meta.page,status:.meta.status,warnings:.meta.warnings}, (.data.buckets[] | {by,computes})'
```

Pass `.meta.page.after` to `--cursor` for further log records. Check warnings, status and bucket limits before reading an aggregate as complete. Adding `--group-by status` gives a breakdown, but `--limit` defaults to 10 groups per facet and can omit groups without warning. Use the ungrouped query for the total.

Before using indexed logs to count or rule out events, check `num_retention_days` and add `exclusions:[.exclusion_filters[]? | select(.is_enabled) | .filter]` to the index projection. Each log goes to the first matching index, where only the first matching enabled exclusion applies (`sample_rate` of `1` excludes all eligible logs). Even within retention, exclusions can hide events. Outside retention a query can return `done` with no warnings and no buckets. If coverage is uncertain, limit the conclusion to indexed logs.

If an archive may contain older or excluded logs, propose Archive Search or rehydration for the narrowest useful time range and get approval for the cost before starting either. Both charge for scans, and rehydration also bills for indexing, even if canceled.

For LLM Observability, search spans by ML app and trace ID, or replace the trace filter with `--query "@session_id:$session_id"` for a session spanning traces. Add `--span-kind tool` for tool calls. Project spans from the full response: `--summary` drops its pagination metadata.

```sh
pup --read-only --output json --no-envelope llm-obs spans search --ml-app "$ml_app" --trace-id "$trace_id" --from "$start" --to "$end" --limit 50 | jq -rc 'del(.spans), (.spans[] | [.span_id,.parent_id,.name,.span_kind,.status,.start_ms,.duration_ms] | @tsv)'
```

Continue with `--cursor` when the response supplies a continuation. Input tokens are at `.llm_info.input_tokens`. The CLI forwards the other token metrics and the page metadata without defining their schema, so inspect one span's field paths before selecting another metric; a missing metric or unrecognized continuation leaves totals unverified.
