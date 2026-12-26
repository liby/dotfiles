-- Spaces across separate commits; rime-ice's cn_en_spacer spaces the inside of one candidate.
-- The commit history records candidates, text committed through the engine, and unmodified
-- printable keys passed through. It cannot see the host's text, so a caret moved without ending
-- the input session leaves a stale entry.

local kNoop = 2

local function char_class(code)
  if not code then
    return nil
  end
  if (code >= 0x30 and code <= 0x39) or (code >= 0x41 and code <= 0x5A)
      or (code >= 0x61 and code <= 0x7A) or (code >= 0x2160 and code <= 0x2188) then
    return "alnum"
  end
  if (code >= 0x3400 and code <= 0x4DBF) or (code >= 0x4E00 and code <= 0x9FFF)
      or (code >= 0xF900 and code <= 0xFAFF) or (code >= 0x20000 and code <= 0x3FFFF) then
    return "han"
  end
  return nil
end

local function needs_space(before, after)
  local a, b = char_class(before), char_class(after)
  return a ~= nil and b ~= nil and a ~= b
end

local function last_code(text)
  local last = utf8.offset(text, -1)
  return last and utf8.codepoint(text, last)
end

-- Keys that move the caret or act on the host's text end the run the history describes, with any
-- modifier: librime itself forgets the history only on a bare Return or BackSpace.
local caret_keys = {
  Left = true, Right = true, Up = true, Down = true, Home = true, End = true,
  Page_Up = true, Page_Down = true, Tab = true, Escape = true,
  Return = true, BackSpace = true,
}

local processor = {}

function processor.init(env)
  local context = env.engine.context
  env.edit_ms = 0
  local committed = false
  -- On focus loss Squirrel can send raw input to the app without firing Rime's commit_notifier.
  -- Ignore recent edits and wait one key in case the punctuator refills the input after a decimal point.
  env.commit_connection = context.commit_notifier:connect(function()
    committed = true
  end)
  env.update_connection = context.update_notifier:connect(function(ctx)
    env.session_ended = ctx.input == "" and not committed
      and rime_api.get_time_ms() - env.edit_ms > 50
    committed = false
  end)
end

function processor.fini(env)
  env.commit_connection:disconnect()
  env.update_connection:disconnect()
end

function processor.func(key, env)
  if key:release() then
    return kNoop
  end
  local context = env.engine.context
  local history = context.commit_history
  if env.session_ended then
    history:clear()
    env.session_ended = false
  elseif env.remaining then
    history:clear()
    history:push("raw", env.remaining)
  end
  env.remaining = nil
  local previous = last_code(history:latest_text())

  local name = key:repr()
  if context:is_composing() then
    if name == "BackSpace" or name == "Escape" then
      env.edit_ms = rime_api.get_time_ms()
    end
    -- Return commits the raw input instead of a candidate, so the filter never sees it.
    if name == "Return" and needs_space(previous, context.input:byte()) then
      env.engine:commit_text(" ")
    end
    return kNoop
  end

  if name == "BackSpace" then
    -- A bare BackSpace clears librime's entire history but usually deletes one character.
    local parts = history:to_table()
    for i, record in ipairs(parts) do
      parts[i] = record.text
    end
    local text = table.concat(parts)
    env.remaining = text:sub(1, (utf8.offset(text, -1) or 1) - 1)
    return kNoop
  end
  if key:ctrl() or key:super() or caret_keys[name:match("[^+]+$")] then
    history:clear()
    return kNoop
  end

  local code = key.keycode
  -- librime records a passed-through key only when it carries no modifier, so a space typed with
  -- Shift or Caps Lock still held would leave the history ending in the text before it.
  if code == 0x20 and key.modifier ~= 0 then
    history:push("thru", " ")
    return kNoop
  end

  -- Digits, and letters typed with Caps Lock on, reach the app without a candidate for the filter
  -- to space.
  if (key:caps() or (code >= 0x30 and code <= 0x39)) and needs_space(previous, code) then
    env.engine:commit_text(" ")
  end
  return kNoop
end

local filter = {}

function filter.func(translation, env)
  local previous = last_code(env.engine.context.commit_history:latest_text())
  for cand in translation:iter() do
    if cand.start == 0 and needs_space(previous, utf8.codepoint(cand.text)) then
      -- Learning unwraps one shadow, including when traditionalization already wrapped the phrase.
      yield(cand:get_genuine():to_shadow_candidate(cand.type, " " .. cand.text, cand.comment, false))
    else
      yield(cand)
    end
  end
end

return { processor = processor, filter = filter }
