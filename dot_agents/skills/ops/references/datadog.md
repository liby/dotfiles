Sign in with `pup auth login`.

Request raw API JSON with `--output json --no-envelope`. Count with `logs aggregate`: a `logs search` page holds sample records, not a count.

```sh
pup --read-only --output json --no-envelope logs search --query "$query" --from "$start" --to "$end" --limit 25 | jq -c '{page:.meta.page,status:.meta.status,warnings:.meta.warnings}, (.data[] | {id,time:.attributes.timestamp,service:.attributes.service,message:.attributes.message})'
pup --read-only --output json --no-envelope logs aggregate --query "$query" --from "$start" --to "$end" --compute 'count,percentile(@duration, 95)' --group-by status | jq -c '{page:.meta.page,status:.meta.status,warnings:.meta.warnings}, (.data.buckets[] | {by,computes})'
```

Pass `.meta.page.after` to `--cursor` for further log records. Check warnings, status and bucket limits before reading an aggregate as complete.

For LLM Observability, search spans by ML app and trace ID, or replace the trace filter with `--query "@session_id:$session_id"` for a session spanning traces. Add `--span-kind tool` for tool calls. Project spans from the full response: `--summary` drops its pagination metadata.

```sh
pup --read-only --output json --no-envelope llm-obs spans search --ml-app "$ml_app" --trace-id "$trace_id" --from "$start" --to "$end" --limit 50 | jq -rc 'del(.spans), (.spans[] | [.span_id,.parent_id,.name,.span_kind,.status,.start_ms,.duration_ms] | @tsv)'
```

Continue with `--cursor` when the response supplies a continuation. Input tokens are at `.llm_info.input_tokens`. The CLI forwards the other token metrics and the page metadata without defining their schema, so inspect one span's field paths before selecting another metric; a missing metric or unrecognized continuation leaves totals unverified.
