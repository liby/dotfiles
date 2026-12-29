#!/usr/bin/env bash

set -eu
HOOK="$(cd "$(dirname "$0")" && pwd)/executable_git-protect-branches"
ZERO=0000000000000000000000000000000000000000

FIXTURE=$(mktemp -d)
trap 'rm -rf "$FIXTURE"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
git init -q -b stable "$FIXTURE/seed"
git -C "$FIXTURE/seed" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m init
git clone -q --bare "$FIXTURE/seed" "$FIXTURE/remote.git"
git clone -q "$FIXTURE/remote.git" "$FIXTURE/clone"
git init -q "$FIXTURE/unlinked"
git -C "$FIXTURE/unlinked" remote add origin "$FIXTURE/remote.git"

PASS=0
FAIL=0

run_case() {
  local name=$1 expected=$2 repo=$3 ref=$4 marker=${5-CODEX_THREAD_ID=t} got status=0 err
  err=$(cd "$repo" && printf 'refs/heads/x %s %s %s\n' "$ZERO" "$ref" "$ZERO" |
    env -u ANTIGRAVITY_CONVERSATION_ID -u CLAUDE_CODE_CHILD_SESSION -u CODEX_THREAD_ID -u PI_CODING_AGENT ${marker:+"$marker"} \
      sh "$HOOK" origin "$FIXTURE/remote.git" 2>&1 >/dev/null) || status=$?
  if [[ $status -eq 0 ]]; then
    got=pass
  elif [[ $status -eq 1 && $err == "git-protect-branches: refused the push to ${ref#refs/heads/};"* ]]; then
    got=refuse
  else
    got=error
  fi
  if [[ "$got" == "$expected" ]]; then
    printf 'ok   %-6s %s\n' "$got" "$name"
    PASS=$((PASS + 1))
  else
    printf 'FAIL want=%-6s got=%-6s %s\n' "$expected" "$got" "$name"
    FAIL=$((FAIL + 1))
  fi
}

run_case "listed name" refuse "$FIXTURE/clone" refs/heads/main
run_case "release series" refuse "$FIXTURE/clone" refs/heads/release/1.2
run_case "feature branch" pass "$FIXTURE/clone" refs/heads/feature/x
run_case "tag" pass "$FIXTURE/clone" refs/tags/v1.0.0
run_case "default from remote HEAD ref" refuse "$FIXTURE/clone" refs/heads/stable
run_case "default asked from the remote" refuse "$FIXTURE/unlinked" refs/heads/stable
run_case "Antigravity CLI marker" refuse "$FIXTURE/clone" refs/heads/main ANTIGRAVITY_CONVERSATION_ID=t
run_case "Claude Code marker" refuse "$FIXTURE/clone" refs/heads/main CLAUDE_CODE_CHILD_SESSION=1
run_case "Pi marker" refuse "$FIXTURE/clone" refs/heads/main PI_CODING_AGENT=true
run_case "no agent marker" pass "$FIXTURE/clone" refs/heads/main ""

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
