#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

if [[ ! -x "$HOME/.local/bin/claude" ]]; then
  step /bin/bash -o pipefail -c 'curl -fsSL https://claude.ai/install.sh | bash'
fi

# Pi installs through the pi.dev installer into a managed install and needs
# Node.js. reconcile-dev-tools installs it too but sorts after this script, and
# without Node the Pi installer downloads a standalone copy that proto does not own.
# The installer exits 0 when its prompt is declined; failing then keeps run_once from
# recording Pi as installed.
if [[ ! -x "$HOME/.local/bin/pi" ]]; then
  step /opt/homebrew/bin/proto install node --config-mode global
  curl -fsSL https://pi.dev/install.sh | sh
  [[ -x "$HOME/.local/bin/pi" ]] || {
    print -u2 -r -- "$step_red✗$step_reset The Pi installer exited without installing Pi; rerun chezmoi apply to install it"
    exit 1
  }
fi

# Run the installer outside step so it can ask for acceptance of Atlassian's terms.
if [[ ! -x "$HOME/.local/bin/twg" ]]; then
  curl -fsSL https://teamwork-graph.atlassian.com/cli/install | bash -s -- --skip-skills --skip-login
fi
# A retry can find the binary while the installer's LaunchAgent is still active.
# twg refreshes OAuth on demand and unattended-upgrades handles upgrades.
step "$HOME/.local/bin/twg" upkeep disable
