#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

if (( $+commands[rex] )); then
  rex --autostart=false skill status --json | jq -r --arg mark "$step_yellow!$step_reset" '
    .harnesses[] | select(.detected) | .id as $agent | .items[]
    | select(.kind == "hook" and .state != "current" and .state != "unsupported")
    | "\($mark) Rex reports the \($agent) hook in \(.path) as \(.state); see Hook drift in .github/CONCEPTS.md"' >&2
fi
