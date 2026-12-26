#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

# Setting a handler can block apply on a macOS confirmation dialog.
osascript -l JavaScript - "$step_yellow!$step_reset" <<'JXA'
ObjC.import('AppKit')
const workspace = $.NSWorkspace.sharedWorkspace
const UTType = $.NSClassFromString('UTType')

function run([mark]) {
  for (const [name, id, extensions] of [
    ['VS Code', 'com.microsoft.VSCode', ['md', 'json', 'yaml']],
    ['Chrome', 'com.google.Chrome', ['html']],
  ]) {
    const missing = extensions.filter(ext => {
      const url = workspace.URLForApplicationToOpenContentType(UTType.typeWithFilenameExtension(ext))
      return url.isNil() || $.NSBundle.bundleWithURL(url).bundleIdentifier.js !== id
    })
    if (missing.length) {
      const types = new Intl.ListFormat('en').format(missing.map(ext => `.${ext}`))
      console.log(`${mark} Set ${name} as the default app for ${types} files in Finder`)
    }
  }
}
JXA
