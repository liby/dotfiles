#!/usr/bin/env bash
# Renders the hook with the shared reminder fragments and checks that each
# registered event gets its own reminders in the form that event reads.

set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
FRAGMENTS="$HERE/../../.chezmoitemplates/agents/reminders"

SCRIPT=$(mktemp)
trap 'rm -f "$SCRIPT"' EXIT
# Replace each includeTemplate line with the fragment it names.
while IFS= read -r line; do
  if [[ $line =~ includeTemplate\ \"agents/reminders/([a-z-]+)\.md\" ]]; then
    cat "$FRAGMENTS/${BASH_REMATCH[1]}.md"
  else
    printf '%s\n' "$line"
  fi
done <"$HERE/executable_reminders.sh.tmpl" >"$SCRIPT"

PASS=0
FAIL=0
check() {
  if [ "$2" = "$3" ]; then
    printf '  ok   %s\n' "$1"
    PASS=$((PASS + 1))
  else
    printf '  FAIL %s\n' "$1"
    FAIL=$((FAIL + 1))
  fi
}

check "SessionStart prints the compaction reminder, then the evidence reminder" \
  "$(printf '{"hook_event_name":"SessionStart","source":"compact"}' | sh "$SCRIPT")" \
  "$(cat "$FRAGMENTS/compaction.md"; echo; cat "$FRAGMENTS/evidence.md")"
check "UserPromptSubmit prints the evidence reminder" \
  "$(printf '{"hook_event_name":"UserPromptSubmit","prompt":"hi"}' | sh "$SCRIPT")" \
  "$(cat "$FRAGMENTS/evidence.md")"
check "SubagentStart passes the evidence reminder as additionalContext" \
  "$(printf '{"hook_event_name":"SubagentStart","agent_type":"Explore"}' | sh "$SCRIPT" |
    jq -r 'select(.hookSpecificOutput.hookEventName == "SubagentStart") | .hookSpecificOutput.additionalContext')" \
  "$(cat "$FRAGMENTS/evidence.md")"
printf '\n=== %d passed, %d failed ===\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
