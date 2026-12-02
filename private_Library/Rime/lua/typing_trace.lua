-- Appends what Rime sees of typing to typing_trace.jsonl in the user data directory, in order, for
-- a usage review of typos, wrongly learned phrases, and candidate order, none of which the user
-- dictionary records. Which sequences were corrections is left to the review, so one recording can
-- answer later questions. Four events:
--   commit  a composition committed: its raw input, the text, the candidate index picked in each
--           segment, and the first candidate wherever it was passed over, with the input it covers
--   edit    the raw input changed other than by appending (BackSpace, Escape, a caret edit, or the
--           client ending the composition): the input replaced, the new input, the last key
--           pressed, and the milliseconds since it, which are well above zero when no key did it
--   key     a key no processor handled; one with no modifier other than Shift ends the window in
--           which librime discards the learning of the previous commit. A printable key is
--           recorded without saying which. A letter typed with Caps Lock on, which
--           caps_lock_passthrough takes and commits itself, is recorded with "taken"
--   end     the session closed, which also settles pending learning in every session
-- Other text that a processor commits through engine:commit_text (the spacer's space, a bracket
-- pick) raises none of these. The file holds all text committed through this schema.
-- Temporary: remove this module, its processor line, and its hash line in the deploy hook once that
-- review is done.

local kNoop = 2

local function quote(text)
  return '"' .. text:gsub('[%c"\\]', function(c)
    return string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function record(env, event, fields)
  local file = assert(io.open(env.path, "a"))
  assert(file:write(string.format('{"t":%d,"ms":%d,"s":%d,"e":"%s"%s}\n',
                                  os.time(), rime_api.get_time_ms(), env.session, event, fields)))
  file:close()
end

local function on_commit(env, ctx)
  local picks, passed = {}, {}
  for _, segment in ipairs(ctx.composition:toSegmentation():get_segments()) do
    picks[#picks + 1] = segment.selected_index
    if segment.selected_index > 0 then
      -- The order changes as the dictionary learns, so the candidate passed over is kept here. It
      -- can cover more input than the pick, which shortened the segment.
      local first = segment:get_candidate_at(0)
      passed[#passed + 1] = string.format(
        '{"code":%s,"first":%s,"text":%s}',
        quote(ctx.input:sub(segment.start + 1, math.max(segment._end, first._end))),
        quote(first.text), quote(segment:get_selected_candidate().text))
    end
  end
  -- Return commits the raw input after dropping the segments, so the first candidate it passed
  -- over is the one seen at that key.
  if #picks == 0 and env.first then
    passed[1] = string.format('{"code":%s,"first":%s}', quote(ctx.input), quote(env.first))
  end
  record(env, "commit", string.format(
    ',"code":%s,"text":%s,"picks":"%s"%s',
    quote(ctx.input), quote(ctx:get_commit_text()), table.concat(picks, ","),
    #passed > 0 and ',"passed":[' .. table.concat(passed, ",") .. "]" or ""))
  env.input = ""
end

local function on_update(env, ctx)
  local input = ctx.input
  if input:sub(1, #env.input) ~= env.input then
    record(env, "edit", string.format(
      ',"code":%s,"to":%s,"key":%s,"lag":%d',
      quote(env.input), quote(input), quote(env.key), rime_api.get_time_ms() - env.key_ms))
  end
  env.input = input
end

local function is_shortcut(key)
  return key:ctrl() or key:alt() or key:super()
end

local function on_unhandled_key(env, key)
  if key:release() then
    return
  end
  local name, code = key:repr(), key.keycode
  if code > 0x20 and code < 0x7f and not is_shortcut(key) then
    name = name:gsub("[^+]+$", "char")
  end
  record(env, "key", ',"key":' .. quote(name))
end

local processor = {}

function processor.init(env)
  local context = env.engine.context
  env.path = rime_api.get_user_data_dir() .. "/typing_trace.jsonl"
  -- Each client has its own session, and a BackSpace in one says nothing about a commit in another.
  env.session = rime_api.get_time_ms()
  env.input, env.key, env.key_ms = "", "", 0
  env.connections = {
    context.commit_notifier:connect(function(ctx) on_commit(env, ctx) end),
    context.update_notifier:connect(function(ctx) on_update(env, ctx) end),
    context.unhandled_key_notifier:connect(function(_, key) on_unhandled_key(env, key) end),
  }
end

function processor.fini(env)
  for _, connection in ipairs(env.connections) do
    connection:disconnect()
  end
  record(env, "end", "")
end

-- Runs first only to note the key, and the first candidate it meets, for the events that follow.
function processor.func(key, env)
  if not key:release() then
    env.key, env.key_ms = key:repr(), rime_api.get_time_ms()
    local segment = env.engine.context.composition:back()
    local first = segment and segment:get_candidate_at(0)
    env.first = first and first.text
    local code = key.keycode
    if key:caps() and not is_shortcut(key) and code < 0x80 and string.char(code):find("%a") then
      record(env, "key", ',"key":"Lock+char","taken":true')
    end
  end
  return kNoop
end

return { processor = processor }
