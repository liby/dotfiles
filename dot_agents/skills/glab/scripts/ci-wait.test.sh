#!/usr/bin/env bash

set -eu
SCRIPT="$(cd "$(dirname "$0")" && pwd)/executable_ci-wait"
SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
OLD=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
MERGE=cccccccccccccccccccccccccccccccccccccccc
MR=https://gitlab.example.com/group/project/-/merge_requests/7

FIXTURE=$(mktemp -d)
trap 'rm -rf "$FIXTURE"' EXIT

# A stub glab answers the n-th call for a key from $CASE/<key>.<n>, or else from $CASE/<key>.
mkdir "$FIXTURE/bin"
cat >"$FIXTURE/bin/glab" <<'EOF'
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
chmod +x "$FIXTURE/bin/glab"

PASS=0
FAIL=0

new_case() {
  CASE=$FIXTURE/$1
  args=("$MR" --timeout 10s)
  mkdir "$CASE"
  printf '' >"$CASE/bridges"
  printf '' >"$CASE/statuses"
}

answer() { printf '%s\n' "$2" >"$CASE/$1"; }

expect() {
  local name=$1 want=$2 status=0 out text ok=1
  shift 2
  out=$(CASE=$CASE CI_WAIT_INTERVAL=0.1 PATH="$FIXTURE/bin:$PATH" zsh "$SCRIPT" "${args[@]}" 2>&1) || status=$?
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

mr() { printf '{"sha":"%s","head_pipeline":{"id":100,"project_id":10,"sha":"%s","ref":"%s","status":"%s","web_url":"https://gitlab.example.com/p/100"}}' "$SHA" "$1" "${3:-refs/merge-requests/7/head}" "$2"; }
job() { printf '{"id":%s,"name":"%s","status":"%s","allow_failure":%s,"web_url":"https://gitlab.example.com/j/%s"}\n' "$1" "$2" "$3" "${4:-false}" "$1"; }

new_case pass
args=("$MR" --timeout 90)
answer mr.1 "$(mr "$SHA" running)"
answer mr "$(mr "$SHA" success)"
answer jobs.1 "$(job 1 test running)"
answer jobs "$(job 1 test success)$(job 2 review manual true)"
answer statuses "$(job 1 test success)"
expect "pipeline passes after a running poll" 0 https://gitlab.example.com/p/100

new_case fail
answer mr "$(mr "$SHA" failed)"
answer jobs "$(job 1 test failed)$(job 2 flaky failed true)"
expect "a failed job" 1 https://gitlab.example.com/j/1

new_case external
answer mr "$(mr "$SHA" running)"
answer jobs "$(job 1 test success)"
answer statuses "$(job 1 test success)"'{"id":9,"name":"visual review","status":"pending","allow_failure":false,"target_url":"https://review.example.com/9","description":"Waiting for changes to be accepted"}'
expect "an external status waits for a person" 2 https://review.example.com/9 "Waiting for changes to be accepted"

new_case manual
answer mr "$(mr "$SHA" manual)"
answer jobs "$(job 1 test success)$(job 2 approve manual)$(job 3 deploy created)"
expect "a blocking manual job" 2 https://gitlab.example.com/j/2

new_case merged-results
answer mr "$(mr "$MERGE" success refs/merge-requests/7/merge)"
answer "commit-$MERGE" "{\"parent_ids\":[\"$OLD\",\"$SHA\"]}"
answer jobs "$(job 1 test success)"
expect "a merged results pipeline" 0

new_case new-push
args=(--timeout 9m "$MR")
answer mr.1 "$(mr "$OLD" failed)"
answer "commit-$OLD" "{\"parent_ids\":[\"$MERGE\"]}"
answer mr "$(mr "$SHA" success)"
answer jobs "$(job 1 test success)"
expect "the previous push's pipeline until the new one exists" 0

new_case rollback
args=("$MR")
answer mr.1 "$(mr "$OLD" success)"
answer "commit-$OLD" "{\"parent_ids\":[\"$SHA\"]}"
answer mr "$(mr "$SHA" failed)"
answer jobs "$(job 1 test success)"
expect "the dropped commit's pipeline until the current head has one" 1 https://gitlab.example.com/p/100

new_case timeout
answer mr "$(mr "$SHA" running)"
answer jobs "$(job 1 test running)"
args=("$MR" --timeout 1s)
expect "timeout" 124

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
