#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

# Runs on every apply because the rex-plugins external can pull new plugin code without a change
# in source. The server reads init.lua when it starts and does not watch it, so only a running one
# needs to reread it.
if (( $+commands[rex] )) && rex --autostart=false server status >/dev/null 2>&1; then
  # The plain output leads with the server's load count, which means nothing here, and `step` would
  # hide the warnings that Rex reports with exit status 0, so print only the diagnostics.
  rex --autostart=false config reload --json |
    jq -r --arg mark "$step_yellow!$step_reset" '.diagnostics[]? | "\($mark) " + ([.severity, .source // empty, .message] | join(": "))' >&2
fi
