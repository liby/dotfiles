#!/usr/bin/env bash

set -eu
HOOK="$(cd "$(dirname "$0")" && pwd)/executable_pre-bash-check-git-writes.sh"
PASS=0
FAIL=0

run_case() {
  local expected=$1 command=$2 unsandboxed=${3:-false} output status=0 got
  output=$(jq -nc --arg c "$command" --argjson u "$unsandboxed" \
    '{tool_name: "Bash", tool_input: ({command: $c} + (if $u then {dangerouslyDisableSandbox: true} else {} end))}' \
    | bash "$HOOK") || status=$?
  if [[ $status -ne 0 ]]; then
    got="exit-$status"
  elif [[ -z "$output" ]]; then
    got=allow
  elif ! jq -e '.hookSpecificOutput | .hookEventName == "PreToolUse" and .permissionDecision == "deny"' <<<"$output" >/dev/null 2>&1; then
    got=malformed
  elif jq -e '.hookSpecificOutput.permissionDecisionReason | test("dangerouslyDisableSandbox")' <<<"$output" >/dev/null; then
    got=other
  else
    got=shape
  fi
  if [[ "$got" == "$expected" ]]; then
    printf 'ok   %-5s %s\n' "$got" "$command"
    PASS=$((PASS + 1))
  else
    printf 'FAIL want=%-5s got=%-9s %s\n' "$expected" "$got" "$command"
    FAIL=$((FAIL + 1))
  fi
}

# Sandboxed shapes that must be retried as plain git or with dangerouslyDisableSandbox.
run_case shape 'git rebase origin/main 2>&1 | tail -20; git status --short'
run_case shape 'git rebase main && git -C ../other status'
run_case shape "git rebase \"\$(echo main)\""
run_case shape 'git stash pop stash@{1} | tail'
run_case other 'GIT_SEQUENCE_EDITOR=: git rebase -i HEAD~3 2>&1 | tail -3'
run_case other 'env GIT_SEQUENCE_EDITOR=: git rebase -i HEAD~3'
run_case other 'cd /tmp/repo && git pull --ff-only'
run_case other 'git -C "../other repo" rebase main'
run_case other 'git -c sequence.editor=: rebase -i HEAD~3'
run_case other 'git --git-dir=/tmp/x/.git checkout main'

# Plain exempt git calls, read-only calls, quoted/heredoc mentions, and unsandboxed calls.
run_case allow 'git rebase origin/main 2>&1'
run_case allow 'git fetch origin && git rebase origin/main'
run_case allow 'git rebase main 2>&1 && git status'
run_case allow 'git fetch origin; git rebase origin/main || git rebase --abort'
run_case allow $'git switch main\ngit pull'
run_case allow 'LANG=C git pull --ff-only'
run_case allow 'git --no-pager checkout -- README.md'
run_case allow 'git stash list | head'
run_case allow 'git rebase --show-current-patch | head'
run_case allow 'git log --oneline | grep merge | head'
run_case allow 'echo "checkpoint; git rebase origin/main"'
run_case allow $'cat > notes.md <<\'EOF\'\ngit switch main\nEOF\nwc -l notes.md'
run_case allow 'git rebase origin/main 2>&1 | tail -5' true
run_case allow 'npm test 2>&1 | tail -20'

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
