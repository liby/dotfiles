-- Puts the selection into the focused pane's input as a Markdown quote, so a
-- reply to an agent shows which passage it answers. Nothing is submitted.
local terminal = "com.superlogical.terminal"

-- Rex can't return its selection, and Claude Code and Codex copy theirs only to
-- the pasteboard, so `save` snapshots the pasteboard and `take` waits for a
-- copy, writes the snapshot back, and prints the copied text. NSFileHandle
-- writes UTF-8 whatever the locale, and the server's environment has none.
local pasteboard = [=[
ObjC.import("AppKit")
function run(argv) {
  const pb = $.NSPasteboard.generalPasteboard
  const out = s => $.NSFileHandle.fileHandleWithStandardOutput.writeData($(s).dataUsingEncoding($.NSUTF8StringEncoding))
  if (argv[0] === "save") {
    const items = []
    const all = pb.pasteboardItems
    for (let i = 0; i < all.count; i++) {
      const item = all.objectAtIndex(i), types = item.types, entry = []
      for (let j = 0; j < types.count; j++) {
        const type = types.objectAtIndex(j), data = item.dataForType(type)
        // A password manager clears what it marks concealed once the change
        // count shows it still on the pasteboard, which a write-back would hide.
        if (type.js === "org.nspasteboard.ConcealedType") {
          out(JSON.stringify({ count: Number(pb.changeCount) }))
          return
        }
        if (!data.isNil()) entry.push([type.js, data.base64EncodedStringWithOptions(0).js])
      }
      items.push(entry)
    }
    out(JSON.stringify({ count: Number(pb.changeCount), items }))
    return
  }
  const saved = JSON.parse($.NSString.alloc.initWithDataEncoding($.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile, $.NSUTF8StringEncoding).js)
  const deadline = Date.now() + Number(argv[1])
  while (pb.changeCount <= saved.count) {
    if (Date.now() > deadline) return
    delay(0.01)
  }
  const text = pb.stringForType($.NSPasteboardTypeString)
  if (saved.items) {
    pb.clearContents
    pb.writeObjects($(saved.items.map(entry => {
      const item = $.NSPasteboardItem.alloc.init
      for (const [type, data] of entry) item.setDataForType($.NSData.alloc.initWithBase64EncodedStringOptions(data, 0), type)
      return item
    })))
  }
  if (!text.isNil()) out(text.js)
}
]=]

-- Kept from the press to the paste that `pane.copy` separates, and used once,
-- since writing back an older snapshot would replace what was copied since.
local saved

-- These keep their own selection while they capture the mouse, copy it on
-- Cmd+C, and ignore Cmd+C without one, while Ctrl+C would interrupt them.
-- Another program could read Cmd+C as something else.
local copies_on_cmd_c = { claude = true, codex = true }

local function program(block_id)
  local info = rex.block.call(terminal, "process", { block_id = block_id })
  local process = info and info.foreground
  return process and (process.argv0 or process.name or ""):match("[^/]*$")
end

-- Pi reports mouse events only in fullscreen, where it keeps the mouse
-- selection itself.
local function tracks_mouse(block_id)
  local info = rex.block.call(terminal, "modes", { block_id = block_id })
  for _, mode in ipairs(info and info.modes or {}) do
    if mode.number == 1000 then return mode.set end
  end
  return false
end

local function selection(block_id)
  local snapshot = saved
  saved = nil
  if not snapshot then return "" end
  -- A selection of Rex's own, such as a Shift-drag one, is already on the
  -- pasteboard, so `take` returns it at once and waits only for Cmd+C.
  local cmd_c = copies_on_cmd_c[program(block_id)]
  if cmd_c then
    assert(rex.block.call(terminal, "input", { block_id = block_id, parts = { { key = "cmd+c" } } }))
  end
  local wait = cmd_c and "500" or "0"
  local result = rex.exec({ "osascript", "-l", "JavaScript", "-e", pasteboard, "take", wait }, { stdin = snapshot })
  return result and result.ok and result.stdout or ""
end

-- Whether the input line has text before the cursor, read from the screen
-- since programs don't report it. The cursor's own cell is dropped because it
-- can show a placeholder's first letter, and so is the prompt mark that Claude
-- Code and Codex put before the input, which Claude Code follows with a
-- no-break space.
local function after_text(block_id)
  local screen = rex.block.call(terminal, "format", {
    block_id = block_id,
    area = { from = { tag = "active", x = 0, y = 0 }, to = "cursor" },
  })
  local line = (screen and screen.content or ""):match("[^\n]*$")
  line = line:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
  line = line:gsub("\194\160", " "):gsub("^%s*❯", ""):gsub("^%s*›", "")
  return line:find("%S") ~= nil
end

local function quote(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = (line:gsub("%s+$", ""))
  end
  while lines[1] == "" do table.remove(lines, 1) end
  while #lines > 0 and lines[#lines] == "" do table.remove(lines) end
  if #lines == 0 then return nil end
  -- Terminal output keeps the program's margin, which means nothing in a quote.
  local margin
  for _, line in ipairs(lines) do
    local lead = line ~= "" and line:match("^%s*")
    if lead and (not margin or #lead < #margin) then margin = lead end
  end
  for i, line in ipairs(lines) do
    lines[i] = line == "" and ">" or "> " .. line:sub(#margin + 1)
  end
  return lines
end

rex.action{
  name = "quote_selection",
  title = "Quote Selection into Prompt",
  args = { paste = "boolean?" },
  run = function(ctx, args)
    if not args.paste then
      saved = assert(rex.exec({ "osascript", "-l", "JavaScript", "-e", pasteboard, "save" })).stdout
      -- Queued actions run in order after this returns.
      rex.client.queue("pane.copy")
      rex.client.queue("quote_selection", { paste = true })
      return
    end
    local lines = quote(selection(ctx.block_id))
    if not lines then
      -- Fullscreen Pi holds its own selection and the prompt in one process,
      -- where the Pi extensions package's Alt+Shift+Q quotes it without the
      -- pasteboard.
      if program(ctx.block_id) == "pi" and tracks_mouse(ctx.block_id) then
        assert(rex.block.call(terminal, "input", { block_id = ctx.block_id, parts = { { key = "alt+shift+q" } } }))
      end
      return
    end
    -- Enter submits in agent prompts, so the quote brings the blank lines that
    -- separate it from text already typed and from the reply that follows.
    -- Claude Code collapses a paste of three or more lines into a placeholder
    -- that hides the quote while the reply is written, so each line is its own
    -- paste.
    local parts = after_text(ctx.block_id) and { { paste = "\n\n" } } or {}
    for _, line in ipairs(lines) do parts[#parts + 1] = { paste = line .. "\n" } end
    parts[#parts + 1] = { paste = "\n" }
    assert(rex.block.call(terminal, "input", { block_id = ctx.block_id, parts = parts }))
  end,
}
