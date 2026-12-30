#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

[[ -x "$HOME/.local/bin/pi" ]] || fail "Pi extensions require ~/.local/bin/pi. Follow the run_once steps in $CHEZMOI_SOURCE_DIR/.github/SETUP.md to reinstall Pi, then rerun chezmoi apply."

step "$HOME/.local/bin/pi" install git:github.com/Entwining/pi-extensions
