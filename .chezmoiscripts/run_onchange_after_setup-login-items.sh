#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

osascript -l JavaScript - "$step_red✗$step_reset" <<'JXA'
ObjC.import('AppKit')
ObjC.import('stdlib')

const apps = [
  'com.hezongyidev.Bob',
  'com.runjuu.Input-Source-Pro',
  'com.mowglii.ItsycalApp',
  'com.raycast.macos',
  'com.nssurge.surge-mac',
  'com.superlogical.rex',
  'com.zzd.Xnip',
]

function run([mark]) {
  const paths = apps.map(id => {
    const url = $.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier(id)
    if (url.isNil()) {
      console.log(`${mark} Install ${id} before adding it to Login Items`)
      $.exit(1)
    }
    return url.path.js
  })

  const events = Application('System Events')
  const existing = events.loginItems.path()
  for (const path of paths) {
    if (!existing.includes(path)) {
      events.loginItems.push(events.LoginItem({path, hidden: false}))
    }
  }
}
JXA
