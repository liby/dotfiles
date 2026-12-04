-- Rex's own confirmation skips programs that report no activity to it. Retire
-- these actions and their bindings when it covers them, which Rex feedback post
-- 1566867932447772732 tracks.
local shells = { bash = true, fish = true, sh = true, zsh = true }

-- `rex.ui.pick` would ask every app connected to the server, including one on
-- another device, so osascript shows the alert on the Mac that pressed the key.
local alert = [=[
ObjC.import("AppKit")
ObjC.import("QuartzCore")
function run(argv) {
  const [kind, message] = argv
  const app = $.NSApplication.sharedApplication
  const rex = $.NSRunningApplication.runningApplicationsWithBundleIdentifier("com.superlogical.rex").firstObject
  const alert = $.NSAlert.alloc.init
  alert.messageText = "Close " + kind + "?"
  alert.informativeText = message
  // `rex.icon` is the bundle icon, not the one the user chose.
  const choice = $.NSUserDefaults.alloc.initWithSuiteName("com.superlogical.rex").stringForKey("Workspace.appIcon").js
  const art = choice && $.NSBundle.bundleWithURL(rex.bundleURL).imageForResource(choice[0].toUpperCase() + choice.slice(1) + "AppIcon")
  if (art && !art.isNil()) {
    // The alternate artwork fills its canvas, while macOS icons, the bundle icon
    // included, keep the body within 824 of 1024 points.
    const icon = $.NSImage.alloc.initWithSize($.NSMakeSize(1024, 1024))
    icon.lockFocus
    art.drawInRectFromRectOperationFraction($.NSMakeRect(100, 100, 824, 824), $.NSZeroRect, $.NSCompositingOperationSourceOver, 1)
    icon.unlockFocus
    alert.icon = icon
  } else {
    alert.icon = rex.icon
  }
  alert.addButtonWithTitle("Close")
  alert.addButtonWithTitle("Cancel")
  alert.window.animationBehavior = $.NSWindowAnimationBehaviorNone
  // A newly ordered window shows its first frame opaque even with alphaValue
  // already 0, so order it off-screen before placing it.
  alert.layout
  alert.window.setFrameOrigin($.NSMakePoint(-20000, -20000))
  alert.window.orderFrontRegardless
  alert.window.alphaValue = 0
  // Window-server bounds start at the top of the primary display, AppKit's at
  // its bottom. A geometrically centered box looks low, hence 0.3.
  const size = alert.window.frame.size
  const front = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly, 0)))
    .find(w => w.kCGWindowOwnerPID == rex.processIdentifier && w.kCGWindowLayer == 0)
  if (front) {
    const { X, Y, Width, Height } = front.kCGWindowBounds
    alert.window.setFrameOrigin($.NSMakePoint(
      X + (Width - size.width) / 2,
      $.NSScreen.screens.firstObject.frame.size.height - Y - (Height - size.height) * 0.3 - size.height,
    ))
  } else {
    alert.window.center
  }
  // Accessory activation brings the alert in front.
  app.setActivationPolicy($.NSApplicationActivationPolicyAccessory)
  app.activateIgnoringOtherApps(true)
  // Escape has failed to reach the alert after it lost focus, even once it was
  // clicked again, so losing focus cancels it.
  ObjC.registerSubclass({
    name: "ConfirmCloseAlert",
    methods: { "resign:": { types: ["void", ["id"]], implementation: () => app.abortModal } },
  })
  const handler = $.ConfirmCloseAlert.alloc.init
  $.NSNotificationCenter.defaultCenter.addObserverSelectorNameObject(handler, "resign:", $.NSApplicationDidResignActiveNotification, $())
  // Keep the fade short, since a click during it already counts as leaving.
  $.NSAnimationContext.beginGrouping
  $.NSAnimationContext.currentContext.duration = 0.2
  $.NSAnimationContext.currentContext.timingFunction = $.CAMediaTimingFunction.functionWithControlPoints(0.23, 1, 0.32, 1)
  alert.window.animator.alphaValue = 1
  $.NSAnimationContext.endGrouping
  // Time out to avoid closing based on an old process snapshot.
  app.performSelectorWithObjectAfterDelayInModes("abortModal", $(), 20, $([$.NSModalPanelRunLoopMode]))
  const response = alert.runModal
  $.NSNotificationCenter.defaultCenter.removeObserver(handler)
  $.NSObject.cancelPreviousPerformRequestsWithTarget(app)
  return response == $.NSAlertFirstButtonReturn ? "close" : "cancel"
}
]=]

-- A superseded alert could still close its target, so a close key ends it.
local pending

local function running(block_id)
  local info = rex.block.call("com.superlogical.terminal", "process", { block_id = block_id })
  local foreground = info and info.foreground
  -- A shell running a command, such as `sh -c` around a pipeline, also reports
  -- itself, so only a login shell, whose argv0 starts with "-", counts as idle.
  if info and (info.last_exit or (foreground and shells[foreground.name] and (foreground.argv0 or ""):sub(1, 1) == "-")) then
    return nil
  end
  -- A failed lookup asks, because a wrong guess ends a running program.
  return foreground and (foreground.script or foreground.argv0 or foreground.name):match("[^/]+$") or "a program of unknown status"
end

-- Rex's own close asks before ending a program that reports `working` or
-- `blocked` (Program Status Protocol), so such a pane needs no alert. For `done`
-- and `error` it asks only while the user has not seen the result, which the
-- server cannot report, so those records leave the pane to the foreground
-- process check. Remove this if Rex's own confirmation can be turned off,
-- since `working` and `blocked` panes would then close unasked.
local function rex_asks(block_id)
  local status = rex.block.call("com.superlogical.terminal", "program_status", { block_id = block_id })
  for _, record in ipairs(status and status.records or {}) do
    if record.state == "working" or record.state == "blocked" then return true end
  end
  return false
end

local function warning(programs, target)
  local last = #programs
  local sentence
  if last == 1 then
    sentence = programs[1] .. " is still running. Closing the " .. target .. " will end it."
  else
    local names = last > 3 and programs[1] .. ", " .. programs[2] .. ", and " .. last - 2 .. " others"
      or table.concat(programs, ", ", 1, last - 1) .. (last > 2 and "," or "") .. " and " .. programs[last]
    sentence = names .. " are still running. Closing the " .. target .. " will end them."
  end
  -- Program names keep their case; only the unknown-status wording starts a sentence.
  return (sentence:gsub("^a program", "A program"))
end

-- The session's active window, the block focused in it, and its block count.
local function focus(session_id)
  local view = assert(rex.call("session.view", { session_id = session_id }))
  for _, window in ipairs(view.windows) do
    if window.window_id == view.active_window_id then
      local blocks = 0
      for _, layer in ipairs(window.layers) do blocks = blocks + #layer.blocks end
      return window.window_id, window.focused_block_id, blocks
    end
  end
end

-- While an action waits for a command, the server keeps handling keys and
-- other actions (`rex.exec` in Rex's Lua reference), so a close key can end
-- the alert. The action closes by ID, which only the client that requested it
-- can undo, so never from the alert's process, and which skips Rex's own
-- confirmation. For a pane on another host, the focus requests the app sends
-- on becoming active again then reach the closed target and fail as "The tab
-- could not be activated", so `app_action` returns a close for the app to
-- make, or nil when focus moved while the alert was open.
local function confirm(kind, programs, method, params, app_action)
  if #programs > 0 then
    local dialog = assert(rex.exec.start({
      "osascript", "-l", "JavaScript", "-e", alert, kind, warning(programs, kind:lower()),
    }))
    pending = dialog
    local result = assert(dialog:wait())
    if pending ~= dialog or not result.ok or result.stdout:match("^%s*(.-)%s*$") ~= "close" then return end
    local action = app_action and app_action()
    if action then
      rex.client.queue(action)
      return
    end
  end
  assert(rex.call(method, params))
end

rex.action{
  name = "confirm_close",
  title = "Close Pane with Confirmation",
  run = function(ctx)
    if pending and pending:running() then pending:kill() end
    if not ctx.block_id or rex_asks(ctx.block_id) then
      rex.client.queue("client.close")
      return
    end
    confirm("Pane", { running(ctx.block_id) },
      "block.close", { session_id = ctx.session_id, block_id = ctx.block_id, undoable = true },
      ctx.server and function()
        local _, block_id, blocks = focus(ctx.session_id)
        if block_id ~= ctx.block_id then return nil end
        -- Unlike `client.close`, these work while Rex is not yet the active app.
        -- `pane.close` refuses a tab's last pane.
        return blocks > 1 and "pane.close" or "client.tab.close"
      end)
  end,
}

rex.action{
  name = "confirm_close_tab",
  title = "Close Tab with Confirmation",
  run = function(ctx)
    if pending and pending:running() then pending:kill() end
    if not ctx.block_id then
      rex.client.queue("client.tab.close")
      return
    end
    local window_id = assert(rex.call("session.describe_block", { session_id = ctx.session_id, block_id = ctx.block_id })).block.window_id
    local programs = {}
    for _, block in ipairs(assert(rex.call("session.list_blocks", { session_id = ctx.session_id })).blocks) do
      if block.window_id == window_id then
        -- Rex then asks once for the whole tab.
        if rex_asks(block.block_id) then
          rex.client.queue("client.tab.close")
          return
        end
        programs[#programs + 1] = running(block.block_id)
      end
    end
    confirm("Tab", programs,
      "session.close_window", { session_id = ctx.session_id, window_id = window_id, undoable = true },
      ctx.server and function() return focus(ctx.session_id) == window_id and "client.tab.close" or nil end)
  end,
}
