#!/bin/zsh
set -euo pipefail

source "$CHEZMOI_SOURCE_DIR/.chezmoiscripts/.lib/step.zsh"

# Remote Rex panes and background commands can also have a TTY.
terminal=
if [[ -t 0 && -t 1 && -z ${SSH_CONNECTION-} && -z ${SSH_TTY-} &&
      " ${(L)CHEZMOI_ARGS-} " != *" --no-tty"(|=true|=t|=1)" "* ]]; then
  terminal=local
  if [[ -n ${REX_BLOCK-} ]]; then
    terminal=$(rex --autostart=false --timeout 1s do -b "$REX_BLOCK" -e '
      local block = rex.session.describe_block{block_id = rex.block_id}.block
      if block.placement ~= "placed" or not block.owner then return end
      local foreground = rex.block.call("com.superlogical.terminal", "process").foreground
      if not foreground or foreground.pid ~= rex.args.chezmoi_pid then return end
      return rex.client.inspect{client_id = block.owner}.client.principal.pid
    ' chezmoi_pid="$PPID" 2>/dev/null) || terminal=
  fi
fi

osascript -l JavaScript - "$step_yellow!$step_reset" "$terminal" <<'JXA'
ObjC.import('AppKit')
const workspace = $.NSWorkspace.sharedWorkspace
const UTType = $.NSClassFromString('UTType')

function opensIn(id, type) {
  const url = workspace.URLForApplicationToOpenContentType(type)
  return !url.isNil() && $.NSBundle.bundleWithURL(url).bundleIdentifier.js === id
}

function localTerminal(terminal) {
  if (terminal === 'local') return true
  if (!terminal) return false
  const client = $.NSRunningApplication.runningApplicationWithProcessIdentifier(Number(terminal))
  return client.bundleIdentifier?.js === 'com.superlogical.rex'
}

function unlocked() {
  const session = ObjC.deepUnwrap(ObjC.castRefToObject($.CGSessionCopyCurrentDictionary()))
  return session?.kCGSSessionOnConsoleKey && !session.CGSSessionScreenIsLocked
}

// Poll because osascript can miss the completion callback.
function confirmed(app, id, type) {
  workspace.setDefaultApplicationAtURLToOpenContentTypeCompletionHandler(app, type, $())
  const deadline = $.NSProcessInfo.processInfo.systemUptime + 30
  while ($.NSProcessInfo.processInfo.systemUptime < deadline) {
    $.NSRunLoop.currentRunLoop.runUntilDate($.NSDate.dateWithTimeIntervalSinceNow(0.2))
    if (opensIn(id, type)) return true
  }
  return false
}

function run([mark, terminal]) {
  const file = ext => ({ ext, type: UTType.typeWithFilenameExtension(ext) })
  const html = file('html')
  // Without access to Launch Services, even HTML resolves to a dynamic type.
  if (html.type.isDynamic) {
    console.log(`${mark} Cannot check default apps here. Run chezmoi apply in a local terminal on this Mac.`)
    return
  }
  for (const [name, id, files] of [
    ['VS Code', 'com.microsoft.VSCode', ['md', 'json', 'yaml'].map(file)],
    ['Chrome', 'com.google.Chrome', [html]],
  ]) {
    const missing = files.filter(({ type }) => !opensIn(id, type))
    if (!missing.length) continue
    const types = new Intl.ListFormat('en').format(missing.map(({ ext }) => `.${ext}`))
    const target = `${name} as the default for ${types} files`
    if (!localTerminal(terminal) || !unlocked()) {
      console.log(`${mark} Run chezmoi apply in a local terminal on this Mac to set ${target}`)
      continue
    }
    const app = workspace.URLForApplicationWithBundleIdentifier(id)
    if (app.isNil()) {
      console.log(`${mark} Install ${name} before setting it as the default for ${types} files`)
      continue
    }
    console.log(`${mark} Confirm the macOS dialogs to set ${target}`)
    // A timeout cannot tell us whether the previous dialog is still open.
    for (const { ext, type } of missing) {
      if (unlocked() && confirmed(app, id, type)) continue
      console.log(`${mark} No change confirmed for .${ext} files. Run chezmoi apply to try again.`)
      return
    }
  }
}
JXA
