#!/usr/bin/env bash
set -euo pipefail

SOURCE="$(cd "$(dirname "$0")" && pwd)/executable_statusline.sh"
fixture=$(mktemp -d)
trap 'rm -rf "$fixture"' EXIT

# Every section runs the whole script. The stubs make any fetch fail instead of
# reaching the real Keychain or endpoint. /usr/bin comes next so the merge runs
# on macOS's own jq 1.7, the oldest one the script meets when Claude Code
# starts without Homebrew on PATH. The date stub moves a tick's clock to $at,
# and the ps stub starts its Claude Code process $age seconds (default 5)
# earlier.
home="$fixture/home"
cache="$home/.cache/claude-statusline"
stubs="$fixture/stubs"
mkdir -p "$cache" "$stubs"
# Fields Claude Code always sends, for sections that do not test them; it also
# passes the compact window from the settings env
export CLAUDE_CODE_AUTO_COMPACT_WINDOW=350000
cc_fields='"model":{"id":"claude-opus-5-5[1m]","display_name":"M"},"context_window":{"context_window_size":1000000,"current_usage":null}'
printf '#!/bin/sh\nexit 7\n' > "$stubs/curl"
printf '#!/bin/sh\nexit 44\n' > "$stubs/security"
cat > "$stubs/date" <<'EOF'
#!/bin/sh
[ -n "$TEST_NOW" ] && [ "$1" = '+%s %m' ] && exec /bin/date -r "$TEST_NOW" '+%s %m'
exec /bin/date "$@"
EOF
cat > "$stubs/ps" <<'EOF'
#!/bin/sh
exec /bin/date -j -r $(( ${TEST_NOW:-$(/bin/date +%s)} - ${TEST_PROCESS_AGE:-5} )) '+%a %b %e %T %Y'
EOF
chmod +x "$stubs/curl" "$stubs/security" "$stubs/date" "$stubs/ps"

# The OAuth token reaches curl on stdin, never in its arguments. The env token
# keeps the Keychain unread, the empty cache makes the tick fetch, and a curl
# ahead of the failing stub records the request and answers it.
fetch="$fixture/fetch"
mkdir "$fetch"
cat > "$fetch/curl" <<EOF
#!/bin/sh
printf '%s\n' "\$@" > "$fixture/argv"
printf 'x\n' >> "$fixture/requests"
cat > "$fixture/headers"
while [ \$# -gt 0 ]; do
  [ "\$1" = -o ] && printf '%s' "\$FETCH_BODY" > "\$2"
  shift
done
printf 200
EOF
chmod +x "$fetch/curl"
fetch_tick() { # response body
  printf '{%s,"cwd":"%s","session_id":"s","version":"test"}' "$cc_fields" "$fixture" |
    env -u CLAUDE_CODE_USE_VERTEX HOME="$home" XDG_CACHE_HOME="$home/.cache" CLAUDE_CODE_OAUTH_TOKEN=SYNTHETIC_AUDIT_SENTINEL FETCH_BODY="$1" \
      PATH="$fetch:$stubs:/usr/bin:$PATH" /bin/bash "$SOURCE" > /dev/null
}
# A plan without a 5h window answers with a null five_hour and no session meter
fetch_tick '{"five_hour":null,"limits":[{"kind":"weekly_all","percent":12,"resets_at":null}]}'
if grep -q 'SYNTHETIC_AUDIT_SENTINEL' "$fixture/argv"; then exit 1; fi
grep -qx '@-' "$fixture/argv"
[ "$(cat "$fixture/headers")" = 'Authorization: Bearer SYNTHETIC_AUDIT_SENTINEL' ]
jq -e '.limits[0].percent == 12' "$cache/usage.json" >/dev/null
[ ! -e "$cache/usage.retry" ]
[ ! -e "$cache/refresh.lock" ]

# A body without limits[] is a failure even with HTTP 200
rm "$cache/usage.json"
fetch_tick '{"error":{"type":"rate_limit_error"}}'
[ ! -e "$cache/usage.json" ]
[ "$(cat "$cache/usage.retry")" = 200 ]
jq -e '.error' "$cache/usage-last-error.json" >/dev/null
# and the next tick waits out the backoff
rm -f "$fixture/requests"
fetch_tick '{"limits":[]}'
[ ! -e "$fixture/requests" ]
printf 'statusline fetch: passed\n'

# Rate-limit sharing: ticks find no OAuth token, so usage.json holds whatever
# snapshot a case writes
now=$(date +%s)
reset=$(( now + 3 * 3600 ))
reset_iso=$(date -u -r "$reset" +%Y-%m-%dT%H:%M:%S)
ended=$(( now - 90 ))
ended_iso=$(date -u -r "$ended" +%Y-%m-%dT%H:%M:%S)
week=$(( now + 4 * 86400 ))
week_iso=$(date -u -r "$week" +%Y-%m-%dT%H:%M:%S)

snapshot_limits() { # limits_json [age in seconds, default 1h]
  printf '{"limits":%s,"extra_usage":{"is_enabled":false}}' "$1" > "$cache/usage.json"
  touch -t "$(date -r $(( now - ${2:-3600} )) +%Y%m%d%H%M.%S)" "$cache/usage.json"
}
snapshot() { # session_percent session_resets_at_iso [age in seconds, default 1h]
  snapshot_limits "[{\"kind\":\"session\",\"percent\":$1,\"resets_at\":\"$2+00:00\"}]" "${3:-3600}"
}
# The script keys its record on its parent, the Claude Code process: ticks
# run straight from this shell share one process, and each ( tick ) is a new one.
# With $token set, a fetch reaches the recording curl and gets $fetched.
tick() { # rate_limits JSON or empty, [session id]; writes the rate rows that rows prints
  local limits=${1:-null}
  printf '{%s,"cwd":"%s","session_id":"%s","version":"test","rate_limits":%s}' "$cc_fields" "$fixture" "${2:-s}" "$limits" |
    env -u CLAUDE_CODE_USE_VERTEX HOME="$home" XDG_CACHE_HOME="$home/.cache" TEST_NOW="${at:-}" TEST_PROCESS_AGE="${age:-}" \
      CLAUDE_CODE_OAUTH_TOKEN="${token:-}" FETCH_BODY="${fetched:-}" PATH="$fetch:$stubs:/usr/bin:$PATH" COLUMNS=120 /bin/bash "$SOURCE" |
    sed $'s/\033\\[[0-9;]*m//g' | grep -E '^(5h|7d|Fable) ' > "$fixture/rows" || true
}
rows() { cat "$fixture/rows"; }
five() { printf '{"five_hour":{"used_percentage":%s,"resets_at":%s}}' "$1" "$2"; }
seven() { printf '{"seven_day":{"used_percentage":%s,"resets_at":%s}}' "$1" "$week"; }
shared_five() { jq -r '.five_hour.used_percentage' "$cache/rate-limits.json"; }
expect() { # description actual pattern
  if ! grep -Eq -- "$3" <<< "$2"; then
    printf 'FAIL %s\n  got: %s\n  want: /%s/\n' "$1" "$2" "$3" >&2
    exit 1
  fi
}
reset_state() { rm -rf "$cache" && mkdir -p "$cache"; }

# Idle replay: a process repeating what it already showed must not win or
# rewrite, even under the new session id /clear gives it
reset_state; snapshot 0.0 "$reset_iso"
at=$(( now - 120 )) tick "$(five 2.1 "$reset")"
( at=$(( now - 60 )) tick "$(five 5 "$reset")" )
touch -t 202001010000 "$cache/rate-limits.json"
before=$(stat -f %m "$cache/rate-limits.json")
tick "$(five 2.1 "$reset")" cleared
expect 'idle replay keeps the later value' "$(rows)" '^5h .* 5% ∙'
[ "$(stat -f %m "$cache/rate-limits.json")" = "$before" ]

# Claude Code drops an ended window from stdin; the windows left are still
# replays, and with no open window known the ended one reads empty
reset_state; snapshot 0.0 "$ended_iso"
at=$(( now - 120 )) tick "{\"five_hour\":{\"used_percentage\":2,\"resets_at\":$ended},\"seven_day\":{\"used_percentage\":40,\"resets_at\":$week}}"
( at=$(( now - 60 )) tick "$(seven 45)" )
tick "$(seven 40)"
expect 'a dropped window does not refresh the others' "$(rows)" '^7d .*45% ∙'
expect 'an ended window reads 0% with no reset time' "$(rows)" '^5h .* 0% ∙ +-- '

# The tick before a process's first message leaves a record, so its first
# values count from when they arrive, not from the process start
reset_state; snapshot 0.0 "$reset_iso" 60
at=$(( now - 300 )) tick
age=600 tick "$(five 20 "$reset")"
expect 'first values after an empty tick are new' "$(rows)" '^5h .* 20% ∙'

# Two processes changed in the same second: neither one's replay undoes the other
reset_state; snapshot 0.0 "$reset_iso"
at=$(( now - 120 )) tick
at=$(( now - 60 )) tick "$(five 100 "$reset")"
( at=$(( now - 120 )) tick; at=$(( now - 60 )) tick "$(five 0 "$reset")" )
tick "$(five 100 "$reset")"
expect 'a same-second replay keeps the shared change' "$(rows)" '^5h .* 0% ∙'
[ "$(shared_five)" = 0 ]

# A process first seen, such as one running before records existed, may replay
# values from any time since it started
reset_state; snapshot 0.0 "$reset_iso"
printf '{"seven_day":{"used_percentage":0,"resets_at":%s,"observed_at":%s}}\n' "$week" $(( now - 60 )) > "$cache/rate-limits.json"
age=86400 tick "$(seven 100)"
expect 'a long-running process cannot replay over a newer value' "$(rows)" '^7d .* 0% ∙'

# A limit reset can zero usage without moving the window's resets_at
reset_state; snapshot 100.0 "$reset_iso"
at=$(( now - 60 )) tick "$(five 100 "$reset")"
tick "$(five 1 "$reset")"
expect 'reset lowers usage within the window' "$(rows)" '^5h .* 1% ∙'
[ "$(shared_five)" = 1 ]
( tick )
expect 'another session follows the reset' "$(rows)" '^5h .* 1% ∙ .*≈$'

# After a reset the endpoint can report no open window at all
reset_state
printf '{"five_hour":{"used_percentage":40,"resets_at":%s,"observed_at":%s}}\n' "$reset" $(( now - 120 )) > "$cache/rate-limits.json"
snapshot_limits '[{"kind":"session","percent":0,"resets_at":null}]' 60
( tick )
expect 'a later snapshot without a window clears the old one' "$(rows)" '^5h .* 0% ∙ +-- ≈'

# A snapshot can outlive the refetch interval, as when refetch backs off after a
# 401, and must not carry the same marker as a neighbour's fresh value
reset_state
snapshot_limits '[{"kind":"session","percent":0,"resets_at":null}]' $(( 50 * 3600 ))
printf '401' > "$cache/usage.retry"
printf '{"seven_day":{"used_percentage":30,"resets_at":%s,"observed_at":%s}}\n' "$week" $(( now - 9000 )) > "$cache/rate-limits.json"
( tick )
expect 'a value past the 3h refetch interval is marked stale' "$(rows)" '^5h .* 0% ∙ +-- +≋ 2d$'
expect 'a younger one keeps the shared marker' "$(rows)" '^7d .*30% ∙ .*≈ 2h$'

# A snapshot fetched after the process's last change wins
reset_state; snapshot 0.0 "$reset_iso"
at=$(( now - 120 )) tick "$(five 3 "$reset")"
snapshot 10.0 "$reset_iso" 60
tick "$(five 3 "$reset")"
expect 'later snapshot beats an older live value' "$(rows)" '^5h .* 10% ∙ +[0-9-]+ [0-9:]+ *$'
[ "$(shared_five)" = 10 ]

# An ended window loses to an open one however recently it was observed
reset_state; snapshot 0.0 "$ended_iso"
printf '{"five_hour":{"used_percentage":97,"resets_at":%s,"observed_at":%s}}\n' "$ended" "$now" > "$cache/rate-limits.json"
at=$(( now - 30 )) tick "$(five 1 "$reset")"
expect 'rollover takes the new window' "$(rows)" '^5h .* 1% ∙ +[0-9-]+ [0-9:]+ *$'
[ "$(shared_five)" = 1 ]

# Windows merge independently, and ≈ marks only the one stdin lacks
reset_state; snapshot 0.0 "$reset_iso"
printf '{"five_hour":{"used_percentage":4,"resets_at":%s,"observed_at":%s}}\n' "$reset" $(( now - 60 )) > "$cache/rate-limits.json"
tick "$(seven 30)"
expect 'shared 5h row is marked' "$(rows)" '^5h .* 4% ∙ .*≈'
expect 'live 7d row is unmarked' "$(rows)" '^7d .*30% ∙ +[0-9-]+ [0-9:]+ *$'
[ "$(jq -r '.seven_day.used_percentage' "$cache/rate-limits.json")" = 30 ]

# Rendering never waits on a busy lock and never overwrites without it
reset_state; snapshot 0.0 "$reset_iso"
printf '{"five_hour":{"used_percentage":3,"resets_at":%s,"observed_at":%s}}\n' "$reset" $(( now - 60 )) > "$cache/rate-limits.json"
mkdir "$cache/refresh.lock"
tick "$(five 4 "$reset")"
expect 'busy lock still renders the merge' "$(rows)" '^5h .* 4% ∙'
[ "$(shared_five)" = 3 ]
rmdir "$cache/refresh.lock"
tick "$(five 4 "$reset")"
[ "$(shared_five)" = 4 ]

# Another session publishes between this tick's read and its lock: each window
# keeps its later observation
reset_state; snapshot 0.0 "$reset_iso"
printf '{"five_hour":{"used_percentage":3,"resets_at":%s,"observed_at":%s}}\n' "$reset" $(( now - 60 )) > "$cache/rate-limits.json"
cat > "$stubs/mkdir" <<EOF
#!/bin/sh
printf '{"five_hour":{"used_percentage":7,"resets_at":%s,"observed_at":%s},"seven_day":{"used_percentage":30,"resets_at":%s,"observed_at":%s}}\n' "$reset" "$now" "$week" $(( now - 60 )) > "$cache/rate-limits.json"
exec /bin/mkdir "\$@"
EOF
chmod +x "$stubs/mkdir"
at=$(( now - 30 )) tick "{\"five_hour\":{\"used_percentage\":4,\"resets_at\":$reset},\"seven_day\":{\"used_percentage\":50,\"resets_at\":$week}}"
rm "$stubs/mkdir"
[ "$(jq -c '[.five_hour.used_percentage, .seven_day.used_percentage]' "$cache/rate-limits.json")" = '[7,50]' ]

# A plan without a 5h window: the snapshot lists no session meter, so older
# 5h values in the shared file and in replays stop rendering
no_session='[{"kind":"weekly_all","percent":45,"resets_at":null}]'
reset_state; snapshot_limits "$no_session" 60
printf '{"five_hour":{"used_percentage":40,"resets_at":%s,"observed_at":%s}}\n' "$reset" $(( now - 120 )) > "$cache/rate-limits.json"
tick "$(seven 45)"
expect 'a meter missing from the snapshot does not render' "$(rows)" '^7d '
if grep -q '^5h' "$fixture/rows"; then exit 1; fi
jq -e 'has("five_hour") | not' "$cache/rate-limits.json" >/dev/null
( age=7200 tick "$(five 40 "$reset")" )
if grep -q '^5h' "$fixture/rows"; then exit 1; fi
( tick "$(five 40 "$ended")" )
if grep -q '^5h' "$fixture/rows"; then exit 1; fi

# An account still on a 5h window: stdin carries it after the snapshot
( tick "$(five 20 "$reset")" )
expect 'a 5h window newer than the snapshot renders' "$(rows)" '^5h .*20% ∙'

# Without any snapshot, stdin alone decides
reset_state
tick "$(five 20 "$reset")"
expect 'no snapshot keeps the stdin window' "$(rows)" '^5h .*20% ∙'

# A scoped meter renders under its server label, marked as from the snapshot,
# in the shared columns
reset_state
snapshot_limits "$(printf '[{"kind":"weekly_all","percent":45,"resets_at":"%s+00:00"},{"kind":"weekly_scoped","percent":37,"resets_at":"%s+00:00","scope":{"model":{"id":null,"display_name":"Fable"},"surface":null}}]' "$week_iso" "$week_iso")" 60
tick "$(seven 45)"
expect 'scoped row' "$(rows)" '^Fable .*37% ∙ +[0-9-]+ [0-9:]+ ≈ 1m$'
expect 'stdin rows sort first' "$(rows | head -1)" '^7d '
[ "$(awk '{ print index($0, "∙") }' "$fixture/rows" | sort -u | wc -l)" -eq 1 ]

# Early refetch: 7d has risen past a snapshot that carries a scoped row
scoped_limits() { # weekly_all_percent fable_percent
  printf '[{"kind":"weekly_all","percent":%s,"resets_at":"%s+00:00"},{"kind":"weekly_scoped","percent":%s,"resets_at":"%s+00:00","scope":{"model":{"id":null,"display_name":"Fable"},"surface":null}}]' "$1" "$week_iso" "$2" "$week_iso"
}
fetched="{\"limits\":$(scoped_limits 71 56)}"
early_case() { # weekly_all_percent [snapshot age, default 2h] [limits JSON]
  reset_state; rm -f "$fixture/requests"
  snapshot_limits "${3:-$(scoped_limits "$1" 22)}" "${2:-7200}"
}

early_case 66
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
[ "$(wc -l < "$fixture/requests")" -eq 1 ]
expect 'an early refetch shows the new scoped value' "$(rows)" '^Fable .*56% ∙ .*≈$'
early_case 67
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
[ ! -e "$fixture/requests" ]
expect 'a smaller rise keeps the snapshot' "$(rows)" '^Fable .*22% ∙ .*≈ 2h$'
early_case 49 1700
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
[ ! -e "$fixture/requests" ]
early_case 49 7200 '[{"kind":"weekly_all","percent":49,"resets_at":null}]'
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
[ ! -e "$fixture/requests" ]
# A failed fetch backs off a full TTL while a snapshot exists, a credential
# failure only 5 minutes
early_case 49
printf '429' > "$cache/usage.retry"
touch -t "$(date -r $(( now - 600 )) +%Y%m%d%H%M.%S)" "$cache/usage.retry"
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
[ ! -e "$fixture/requests" ]
early_case 49
printf 'token' > "$cache/usage.retry"
touch -t "$(date -r $(( now - 600 )) +%Y%m%d%H%M.%S)" "$cache/usage.retry"
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
[ "$(wc -l < "$fixture/requests")" -eq 1 ]
# Another session's 7d triggers it too
early_case 49
printf '{"seven_day":{"used_percentage":71,"resets_at":%s,"observed_at":%s}}\n' "$week" $(( now - 60 )) > "$cache/rate-limits.json"
token=SYNTHETIC_AUDIT_SENTINEL tick
[ "$(wc -l < "$fixture/requests")" -eq 1 ]
# Another session fetches while this one waits for the lock
early_case 49
cat > "$stubs/mkdir" <<EOF
#!/bin/sh
printf '%s' '$fetched' > "$cache/usage.json"
exec /bin/mkdir "\$@"
EOF
chmod +x "$stubs/mkdir"
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
rm "$stubs/mkdir"
[ ! -e "$fixture/requests" ]
expect "another session's refetch shows on this tick" "$(rows)" '^Fable .*56% ∙ .*≈$'
# or fails, which starts the backoff
early_case 49
cat > "$stubs/mkdir" <<EOF
#!/bin/sh
printf '429' > "$cache/usage.retry"
exec /bin/mkdir "\$@"
EOF
chmod +x "$stubs/mkdir"
token=SYNTHETIC_AUDIT_SENTINEL tick "$(seven 71)"
rm "$stubs/mkdir"
[ ! -e "$fixture/requests" ]

printf 'statusline rate-limit sharing: passed\n'

# Gateway (Vertex) session: the stale snapshot and the token would otherwise
# make it fetch, publish, and show the rows
reset_state; rm -f "$fixture/argv"
weekly="[{\"kind\":\"weekly_all\",\"percent\":45,\"resets_at\":\"$week_iso+00:00\"}]"
snapshot_limits "$weekly" 14400
gateway_out=$(printf '{%s,"cwd":"%s","session_id":"s","version":"test","cost":{"total_cost_usd":1.2367}}' "$cc_fields" "$fixture" |
  env HOME="$home" XDG_CACHE_HOME="$home/.cache" CLAUDE_CODE_OAUTH_TOKEN=SYNTHETIC_AUDIT_SENTINEL \
    CLAUDE_CODE_USE_VERTEX=1 LC_ALL=de_DE.UTF-8 FETCH_BODY="{\"limits\":$weekly}" PATH="$fetch:$stubs:/usr/bin:$PATH" COLUMNS=120 /bin/bash "$SOURCE" |
  sed $'s/\033\\[[0-9;]*m//g')
[ "$(wc -l <<< "$gateway_out")" -eq 2 ]
expect 'gateway session cost' "$(tail -1 <<< "$gateway_out")" '^s ∙ \$1\.237$'
gateway_free=$(printf '{%s,"cwd":"%s","session_id":"s","version":"test","cost":{"total_cost_usd":0}}' "$cc_fields" "$fixture" |
  env HOME="$home" XDG_CACHE_HOME="$home/.cache" CLAUDE_CODE_USE_VERTEX=1 PATH="$stubs:/usr/bin:$PATH" /bin/bash "$SOURCE" |
  sed $'s/\033\\[[0-9;]*m//g')
expect 'gateway zero cost hidden' "$(tail -1 <<< "$gateway_free")" '^s$'
gateway_unparsed=$(printf '{%s,"cwd":"%s","session_id":"s","version":"test","cost":{"total_cost_usd":1.2367}}' "$cc_fields" "$fixture" |
  env HOME="$home" XDG_CACHE_HOME="$home/.cache" CLAUDE_CODE_OAUTH_TOKEN=SYNTHETIC_AUDIT_SENTINEL CLAUDE_CODE_USE_VERTEX=1 \
    CLAUDE_CODE_AUTO_COMPACT_WINDOW=350k FETCH_BODY="{\"limits\":$weekly}" PATH="$fetch:$stubs:/usr/bin:$PATH" COLUMNS=120 /bin/bash "$SOURCE" |
  sed $'s/\033\\[[0-9;]*m//g')
expect 'an unparsed window keeps a gateway session off the subscription' "$(tail -1 <<< "$gateway_unparsed")" '^s ∙ \$1\.237$'
[ ! -e "$fixture/argv" ]
[ ! -e "$cache/rate-limits.json" ]
printf 'statusline gateway: passed\n'

# Line 1 for a model holding 153000 context tokens; Context % is their share
# of CC's auto-compact threshold
line1() { # window; prints line 1
  printf '{"cwd":"%s","model":{"id":"claude-opus-5-5[1m]","display_name":"M"},"context_window":{"context_window_size":%s,"current_usage":%s}}' \
    "$fixture" "$1" "$usage" |
    env -u CLAUDE_CODE_OAUTH_TOKEN -u CLAUDE_CODE_USE_VERTEX HOME="$home" XDG_CACHE_HOME="$home/.cache" PATH="$stubs:/usr/bin:$PATH" /bin/bash "$SOURCE" |
    sed $'s/\033\\[[0-9;]*m//g' | head -1
}
usage='{"input_tokens":1000,"output_tokens":2000,"cache_creation_input_tokens":30000,"cache_read_input_tokens":120000}'
expect 'the env sets the compact window' "$(CLAUDE_CODE_AUTO_COMPACT_WINDOW=200000 line1 1000000)" '^Context 91% '
expect 'a smaller model window caps it' "$(line1 300000)" '^Context 57% '
expect 'a window jq cannot parse leaves Context unknown' "$(CLAUDE_CODE_AUTO_COMPACT_WINDOW=350k line1 1000000)" '^Context ◌ '
expect 'no effort segment without effort.level' "$(line1 1000000)" '∙ M$'
expect 'usage CC has not reported yet is unknown, not 0%' "$(usage=null line1 1000000)" '^Context ◌ '

# The dirty marker follows content, and computing it never writes the index
git init -q "$fixture"
printf 'a\n' > "$fixture/tracked"
git -C "$fixture" add tracked
git -C "$fixture" -c user.name=t -c user.email=t@t -c commit.gpgSign=false commit -qm init
touch -t 202001010000 "$fixture/tracked"
cp "$fixture/.git/index" "$fixture/index.before"
expect 'mtime-only change is clean' "$(line1 1000000)" ':[^ ]*[^*] ∙ M$'
cmp -s "$fixture/index.before" "$fixture/.git/index"
printf 'b\n' > "$fixture/tracked"
expect 'content change is dirty' "$(line1 1000000)" '\* ∙ M$'
printf 'statusline line 1: passed\n'
