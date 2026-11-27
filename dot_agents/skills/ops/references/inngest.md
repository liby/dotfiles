Sign in with `inngest login --insecure-storage`, adding `--force` to replace an existing session; the flag saves tokens to a file, where a sandboxed CLI can store refreshed ones. On the approval page choose All environments, Read all, then None for Webhooks, whose read access exposes URLs that can send events, and a 1 year expiration.

Place `--prod` after `api` and before the endpoint for production; without it the CLI calls the local Dev Server. Add `--env "$env_slug"` before the endpoint for environment-specific requests with all-environment credentials.

```sh
inngest api --prod get-functions "$app_id" | jq -r '["page",.page.hasMore,.page.cursor], (.data[] | [.id,.name,.slug]) | @tsv'
runs='["page",.page.hasMore,.page.cursor], (.data[] | [.id,.status,.startedAt,.endedAt]) | @tsv'
inngest api --prod get-function-runs --function-id "$function_id" --time-field startedAt --from "$start" --until "$end" --limit 100 | jq -r "$runs"
inngest api --prod get-event-runs "$event_id" | jq -r "$runs"
inngest api --prod get-function-run "$run_id" | jq -r '.data | [.id,.function.id,.status,.startedAt,.endedAt] | @tsv'
inngest api --prod get-function-trace "$run_id" | jq -r '.data.rootSpan | recurse(.children[]?) | [.id,.stepId,.name,.status,.durationMs] | @tsv'
```

Continue with `--cursor` while `.page.hasMore`. Window bounds are inclusive, so deduplicate run IDs across adjoining windows. Add `--status FAILED` for failures. Request `--include output` only when a step result matters, projecting the matching span's ID, status and output as JSON Lines.
