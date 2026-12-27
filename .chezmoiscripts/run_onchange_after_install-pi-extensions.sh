#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

[[ -x "$HOME/.local/bin/pi" ]] || {
  print -u2 -r -- "$step_red✗$step_reset Pi extensions require ~/.local/bin/pi. Follow the run_once steps in $CHEZMOI_SOURCE_DIR/.github/SETUP.md to reinstall Pi, then rerun chezmoi apply."
  exit 1
}

step "$HOME/.local/bin/pi" install git:github.com/Entwining/pi-extensions
