#!/usr/bin/env bash
# A `modify_` target gets a note without a decision, because `ask` would wait for a person even in auto mode.

command -v jq &>/dev/null || exit 0
command -v chezmoi &>/dev/null || exit 0

file_path=$(jq -r '.tool_input.file_path // empty') || exit 0
[[ "$file_path" == /* ]] || exit 0

source_path=$(chezmoi source-path "$file_path" 2>/dev/null) || exit 0
[[ -n "$source_path" ]] || exit 0

case "${source_path##*/}" in
  encrypted_* | create_encrypted_* | modify_encrypted_*)
    decision="deny"
    reason="This target has an encrypted chezmoi source. Follow the repository's encrypted-file workflow; do not edit ciphertext directly."
    ;;
  modify_private_config.yml)
    decision="deny"
    reason="This file holds glab credentials. Change its settings in the source and run chezmoi apply: $source_path"
    ;;
  modify_*)
    decision=""
    reason="This target is partially managed by chezmoi. Edit unmanaged keys here; edit managed keys in the source and run chezmoi apply: $source_path"
    ;;
  *)
    decision="deny"
    reason="This target is managed by chezmoi. Edit the source and run chezmoi apply: $source_path"
    ;;
esac

jq -n --arg decision "$decision" --arg reason "$reason" '
  {hookSpecificOutput: ({hookEventName: "PreToolUse"} +
    if $decision == "" then {additionalContext: $reason}
    else {permissionDecision: $decision, permissionDecisionReason: $reason} end)}
'
