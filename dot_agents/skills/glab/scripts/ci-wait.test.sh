#!/usr/bin/env bash

set -eu
SCRIPT="$(dirname "$0")/executable_ci-wait"
SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
OLD=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
MERGE=cccccccccccccccccccccccccccccccccccccccc
MR=https://gitlab.example.com/group/project/-/merge_requests/7

FIXTURE=$(mktemp -d)
trap 'rm -rf "$FIXTURE"' EXIT

# A stub glab answers the n-th call for a key from $CASE/<key>.<n>, or else from $CASE/<key>.
cat >"$FIXTURE/glab" <<'EOF'
#!/usr/bin/env bash
case $4 in
  */merge_requests/7) key=mr ;;
  */repository/commits/*/statuses*) key=statuses ;;
  */repository/commits/*) key=commit-${4##*/} ;;
  */jobs*) key=jobs ;;
  */bridges*) key=bridges ;;
esac
count=$(( $(cat "$CASE/$key.count" 2>/dev/null || echo 0) + 1 ))
echo "$count" >"$CASE/$key.count"
if [[ -e $CASE/$key.$count ]]; then cat "$CASE/$key.$count"; else cat "$CASE/$key"; fi
EOF
chmod +x "$FIXTURE/glab"

PASS=0
FAIL=0

new_case() {
  CASE=$(mktemp -d "$FIXTURE/case.XXXXXX")
  args=("$MR" --timeout 10s)
  answer mr "$(mr "$@")"
  answer jobs "$(job 1 test success)"
  answer bridges ""
  answer statuses ""
}

answer() { printf '%s\n' "${@:2}" >"$CASE/$1"; }

expect() {
  local name=$1 want=$2 status=0 out text ok=1
  shift 2
  out=$(CASE=$CASE CI_WAIT_INTERVAL=0.1 PATH="$FIXTURE:$PATH" zsh "$SCRIPT" "${args[@]}" 2>&1) || status=$?
  [[ $status -eq $want ]] || ok=0
  for text; do [[ $out == *"$text"* ]] || ok=0; done
  if [[ $ok -eq 1 ]]; then
    printf 'ok   %-3s %s\n' "$status" "$name"
    PASS=$((PASS + 1))
  else
    printf 'FAIL want=%s got=%s %s\n%s\n' "$want" "$status" "$name" "$out"
    FAIL=$((FAIL + 1))
  fi
}

mr() { printf '{"sha":"%s","head_pipeline":{"id":100,"project_id":10,"sha":"%s","ref":"%s","status":"%s","web_url":"https://gitlab.example.com/p/100"}}' "$SHA" "${2:-$SHA}" "${3:-refs/merge-requests/7/head}" "$1"; }
job() { printf '{"id":%s,"name":"%s","status":"%s","allow_failure":%s,"web_url":"https://gitlab.example.com/j/%s"}' "$1" "$2" "$3" "${4:-false}" "$1"; }

new_case success
args=("$MR" --timeout 90)
answer mr.1 "$(mr running)"
answer jobs.1 "$(job 1 test created)"
answer statuses.1 "$(job 1 test running)"
answer jobs "$(job 1 test success)" "$(job 2 review manual true)" "$(job 3 flaky failed true)"
expect "a job that starts between reads is not an external review" 0 https://gitlab.example.com/p/100

new_case failed
answer jobs "$(job 1 test failed)"
expect "a failed job" 1 https://gitlab.example.com/j/1

new_case skipped
answer jobs ""
expect "a skipped pipeline has no result to wait for" 1 skipped

capture='{"id":9,"name":"visual review","status":"pending","target_url":"https://gitlab.example.com/p/100","description":"Capture in progress"}'
review='{"id":9,"name":"visual review","status":"running","target_url":"https://review.example.com/9","description":"Waiting for visual changes to be accepted"}'

new_case success
answer mr.1 "$(mr running)"
answer statuses.1 "$capture"
answer statuses '{"id":9,"name":"visual review","status":"success"}'
expect "an external check finishes after the last job" 0

new_case running
answer jobs.1 "$(job 1 test success)"
answer jobs.2 "$(job 2 test running)"
answer jobs "$(job 2 test success)"
answer statuses "$capture"
answer statuses.6 "$review"
expect "a retried job gives the capture time to publish a review" 2 https://review.example.com/9 "Waiting for visual changes to be accepted"

new_case running
answer statuses.1 "$review"
expect "a review is reported on the first poll" 2 https://review.example.com/9

new_case canceled
answer statuses "$review"
expect "a canceled pipeline takes precedence over a review" 1 canceled

new_case running
answer statuses "$(job 1 test success)" '{"id":9,"name":"approval","status":"pending","target_url":"https://review.example.com/9","description":"Waiting for approval"}'
expect "an external check stays pending" 2 https://review.example.com/9 "Waiting for approval"

new_case manual
answer jobs "$(job 1 publish manual)" "$(job 3 deploy created)"
answer bridges "$(job 2 approve manual)"
expect "blocking manual jobs and bridges" 2 https://gitlab.example.com/j/1 https://gitlab.example.com/j/2

new_case success "$MERGE" refs/merge-requests/7/merge
answer "commit-$MERGE" "{\"parent_ids\":[\"$OLD\",\"$SHA\"]}"
expect "a merged results pipeline" 0

new_case success
args=(--timeout 9m "$MR")
answer mr.1 "$(mr failed "$OLD")"
expect "the previous push's pipeline until the new one exists" 0

new_case failed
args=("$MR")
answer mr.1 "$(mr success "$OLD")"
answer "commit-$OLD" "{\"parent_ids\":[\"$SHA\"]}"
expect "the dropped commit's pipeline until the current head has one" 1 https://gitlab.example.com/p/100

new_case running
answer jobs "$(job 1 test running)"
args=("$MR" --timeout 1s)
expect "timeout" 124

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
