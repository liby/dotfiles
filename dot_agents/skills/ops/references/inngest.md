Sign in with `inngest login --insecure-storage`, adding `--force` to replace an existing session; the flag saves tokens to a file, where a sandboxed CLI can store refreshed ones. On the approval page choose All environments, Read all, then None for Webhooks, whose read access exposes URLs that can send events, and a 1 year expiration. That read-only token cannot rerun a run, so rerun one the user directed from its page in the Inngest dashboard.

`inngest api` uses the local Dev Server by default. For Inngest Cloud, pass `--prod` before the endpoint. For environment-specific requests with all-environment credentials, also pass the environment ID or slug. For an unfamiliar custom environment, use `inngest api --prod get-account-envs` and select its `.id` by name. To find the app ID within it, use `inngest api --prod --env "$environment" get-apps`.

```sh
inngest api --prod --env "$environment" get-functions "$app_id" | jq -r '["page",(.page.hasMore // false),.page.cursor], ((.data // [])[] | [.id,.name,.slug]) | @tsv'
inngest api --prod --env "$environment" list-events --name "$event_name" --from "$start" --until "$end" | jq -c 'del(.data), (.data[]? | [.id,.name,.receivedAt])'
runs='del(.data), (.data[]? | [.id,.status,.startedAt,.endedAt])'
inngest api --prod --env "$environment" get-function-runs --app-id "$app_id" --function-id "$function_id" --time-field startedAt --from "$start" --until "$end" --limit 100 | jq -c "$runs"
inngest api --prod --env "$environment" get-event-runs "$event_id" | jq -c "$runs"
inngest api --prod --env "$environment" get-function-run "$run_id" | jq -r '.data | [.id,.function.id,.status,.startedAt,.endedAt] | @tsv'
inngest api --prod --env "$environment" get-function-trace "$run_id" | jq -r '.data.rootSpan | recurse(.children[]?) | [.id,.stepId,.name,.status,.durationMs] | @tsv'
```

Continue lists with `--cursor` while `.page.hasMore`. Limit time-based counts and absences to the returned `.metadata.timeRange`, which can start later than requested. Bounds are inclusive, so deduplicate IDs across adjoining windows. Filter the run list with `--status FAILED` for failures.

Trace spans can return `durationMs` as a string. Convert non-null values with `tonumber` before arithmetic in jq.

Look up a known event or run ID directly, even outside the run list's time range. Use `get-event "$event_id" --include payload` for the original input at `.data.payload.data`, `get-event-runs` for executions triggered by that event, and the run ID for status or trace. Event and run IDs look alike, and `get-event-runs` given a run ID returns no runs without an error, so check an ID of unknown kind with `get-function-run` first. Request `--include output` only when a step result matters, projecting the matching span's ID, status and output as JSON Lines.
