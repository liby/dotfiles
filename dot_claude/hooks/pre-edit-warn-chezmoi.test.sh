#!/usr/bin/env bash

set -u
HOOK="$(cd "$(dirname "$0")" && pwd)/executable_pre-edit-warn-chezmoi.sh"

if [[ ! -r "$HOOK" ]]; then
  echo "cannot find hook script at $HOOK" >&2
  exit 1
fi

FIXTURE=$(mktemp -d)
trap 'rm -rf "$FIXTURE"' EXIT
mkdir -p \
  "$FIXTURE/bin" \
  "$FIXTURE/bin-no-chezmoi" \
  "$FIXTURE/bin-no-jq" \
  "$FIXTURE/home" \
  "$FIXTURE/source"

cat >"$FIXTURE/bin/chezmoi" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == source-path ]] || exit 1
case "$2" in
  */home/managed.txt) printf '%s\n' "${FIXTURE_SOURCE}/dot_managed.txt" ;;
  */home/partial.json) printf '%s\n' "${FIXTURE_SOURCE}/modify_partial.json" ;;
  */home/glab.yml) printf '%s\n' "${FIXTURE_SOURCE}/modify_private_config.yml" ;;
  */home/encrypted.txt) printf '%s\n' "${FIXTURE_SOURCE}/encrypted_dot_encrypted.txt.asc" ;;
  */home/encrypted-create.txt) printf '%s\n' "${FIXTURE_SOURCE}/create_encrypted_dot_encrypted-create.txt.asc" ;;
  */home/encrypted-partial.txt) printf '%s\n' "${FIXTURE_SOURCE}/modify_encrypted_dot_encrypted-partial.txt.asc" ;;
  *) exit 1 ;;
esac
EOF
chmod +x "$FIXTURE/bin/chezmoi"
ln -s "$(command -v jq)" "$FIXTURE/bin-no-chezmoi/jq"

PASS=0
FAIL=0

run_case() {
  local name=$1 expected=$2 path=$3 output decision
  output=$(jq -nc --arg p "$path" \
    '{tool_input: {file_path: $p}}' \
    | HOME="$FIXTURE/home" PATH="$FIXTURE/bin:$PATH" \
      FIXTURE_SOURCE="$FIXTURE/source" bash "$HOOK")
  if [[ -z "$output" ]]; then
    decision=allow
  else
    decision=$(jq -r '.hookSpecificOutput.permissionDecision // "allow"' <<<"$output")
  fi
  if [[ "$decision" == "$expected" ]]; then
    printf 'ok   %-5s %s\n' "$decision" "$name"
    PASS=$((PASS + 1))
  else
    printf 'FAIL want=%-5s got=%-5s %s\n' "$expected" "$decision" "$name"
    FAIL=$((FAIL + 1))
  fi
  REPLY=$output
}

fail_reason() {
  printf 'FAIL reason %s\n' "$1"
  FAIL=$((FAIL + 1))
}

run_case "managed absolute target" deny "$FIXTURE/home/managed.txt"
jq -e --arg source "$FIXTURE/source/dot_managed.txt" \
  '.hookSpecificOutput.permissionDecisionReason | contains($source)' <<<"$REPLY" >/dev/null || fail_reason "managed absolute target"

run_case "partially managed target" allow "$FIXTURE/home/partial.json"
jq -e --arg source "$FIXTURE/source/modify_partial.json" \
  '.hookSpecificOutput | (.additionalContext | contains($source)) and (has("permissionDecision") | not)' \
  <<<"$REPLY" >/dev/null || fail_reason "partially managed target"
run_case "glab credentials" deny "$FIXTURE/home/glab.yml"
run_case "unmanaged path" allow "$FIXTURE/home/unmanaged.txt"
for target in encrypted encrypted-create encrypted-partial; do
  run_case "$target target" deny "$FIXTURE/home/$target.txt"
  jq -e '.hookSpecificOutput.permissionDecisionReason
    | contains("encrypted") and (contains("encrypted_dot_encrypted") | not)' \
    <<<"$REPLY" >/dev/null || fail_reason "$target target"
done

for tool in chezmoi jq; do
  status=0
  output=$(jq -nc --arg p "$FIXTURE/home/managed.txt" \
    '{tool_input: {file_path: $p}}' \
    | PATH="$FIXTURE/bin-no-$tool" /bin/bash "$HOOK") || status=$?
  if [[ $status -eq 0 && -z "$output" ]]; then
    printf 'ok   allow missing %s\n' "$tool"
    PASS=$((PASS + 1))
  else
    printf 'FAIL want=allow got=status %s output %s missing %s\n' "$status" "$output" "$tool"
    FAIL=$((FAIL + 1))
  fi
done

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
