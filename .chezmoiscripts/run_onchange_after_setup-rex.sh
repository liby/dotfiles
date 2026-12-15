#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

# The app reads these at launch; apply leaves relaunching it to the user.
domain=com.superlogical.rex
defaults write $domain RexAppUpdateChannel -string snapshot
# Without these markers, Rex asks whether to keep the shortcuts an update changed. Rex builds the
# key names at runtime, so they do not appear as strings in its binary.
defaults write $domain Shortcuts.newSessionSwapPrompt -string asked
defaults write $domain Shortcuts.tabMoveArrowsPrompt -string asked
defaults write $domain Workspace.activePaneBorderOpacity -float 0.15
# Without the migration marker, Rex replaces the saved grouping with priority at launch.
defaults write $domain Workspace.activityGroupingResetToPriority -bool true
defaults write $domain Workspace.activityGrouping -string session
defaults write $domain Workspace.appIconVisibility -string dockOnly
defaults write $domain Workspace.appearance -string dark
defaults write $domain Workspace.cursorShader -string comet
defaults write $domain Workspace.cursorShadersEnabled -bool true
defaults write $domain Workspace.experiments.usesNewQuickSwitcher -bool true
defaults write $domain Workspace.hiddenChromeButtons -array commandPalette newTab
defaults write $domain Workspace.hiddenPaneButtons -array close float minimize splitDown splitRight zoom
defaults write $domain Workspace.inactivePaneSurfaceOpacity -float 1
defaults write $domain Workspace.interfaceStyle -string useTheme
defaults write $domain Workspace.newSessionDirectory -string "$CHEZMOI_SOURCE_DIR"
defaults write $domain Workspace.paneDensity -string compact
defaults write $domain Workspace.paneHeaderVisibility -string always
defaults write $domain Workspace.playsProgramActivitySounds -bool false
defaults write $domain Workspace.showsActivePaneBorder -bool true
defaults write $domain Workspace.showsProgramActivityDockBadge -bool false
defaults write $domain Workspace.sidebarShowsActivity -bool false
defaults write $domain Workspace.tabIconColorMode -string activePanes
defaults write $domain Workspace.tabStyle -string vertical
# Keep a 35 px cell at 12 pt on 2x displays; re-tune for other fonts, sizes, or scales.
defaults write $domain Workspace.terminalCellHeightPercent -float 30
defaults write $domain Workspace.terminalCopyAnimation -bool false
defaults write $domain Workspace.terminalCursorBlinkIntervalMilliseconds -int 0
# Noto Sans Nag Mundari supplies ◌ centered and sized like the terminal font's ●,
# where the system fallback, Menlo, sets it low; it covers little else.
defaults write $domain Workspace.terminalFallbackFontNames -array "PingFang SC" "Noto Sans Nag Mundari"
defaults write $domain Workspace.terminalFontName -string "Inconsolata LGC Nerd Font Mono"
defaults write $domain Workspace.terminalFontPointSize -float 12
# Preserve the distinction between intentionally muted RGB text colors.
defaults write $domain Workspace.terminalImproveTextContrast -bool false
defaults write $domain Workspace.terminalOptionKeyBehavior -string actsAsAlt
defaults write $domain Workspace.terminalPaddingColor -string background
defaults write $domain Workspace.terminalPaddingY -float 10
defaults write $domain Workspace.terminalSelectionRoundedCorners -bool false
defaults write $domain Workspace.terminalSmoothScrolling -bool true
defaults write $domain Workspace.terminalUsesDisplayP3 -bool true
defaults write $domain rex.agents.names-sessions -bool false
defaults write $domain rex.client.remoteControl -bool true
# The experimental quick switcher needs Developer Mode.
defaults write $domain rex.developer-mode-enabled -bool true
defaults write $domain rex.server.tailnet-outbound -bool true
defaults write $domain rex.server.version-channel -string snapshot

if [[ -n $(lsappinfo find bundleid=$domain) ]]; then
  print -u2 -r -- "$step_yellow!$step_reset Reopen the Rex app to apply its settings; leave Rex Server running"
fi
