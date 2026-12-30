-- Temporary local trace. Remove this module and its processor after the typing trial.
-- It contains private input. Direct engine:commit_text calls bypass the commit notifier.
-- Keep events in order: a plain or Shift-only unhandled key ends the undo window,
-- and closing a session can settle pending learning in other sessions.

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

local function after_number(ctx, text)
  -- The spacer prefixes Han after letters too. The history already includes this commit.
  if text:sub(1, 1) ~= " " then return false end
  local parts = ctx.commit_history:to_table()
  for i, record in ipairs(parts) do
    parts[i] = record.text
  end
  local before = table.concat(parts):sub(1, -#text - 1)
  local prefix = before:match("^(.-)%d+%.%d+$") or before:match("^(.-)%d+$")
  return prefix and not prefix:find("[%a_.]$") and not prefix:find("%a[-/:]$")
    and not prefix:find("%d:$")
end

local function on_commit(env, ctx)
  local text = ctx:get_commit_text()
  local segments = ctx.composition:toSegmentation():get_segments()
  local picks, passed = {}, {}
  for i, segment in ipairs(segments) do
    picks[i] = segment.selected_index
    if segment.selected_index > 0 then
      local first = segment:get_candidate_at(0)
      local chosen = segment:get_selected_candidate()
      local detail = chosen.type == "pinyin_slip" and ',"repair":true' or ""
      if #segments > 1 then
        -- Selecting a prefix shortens the segment, even if its first candidate covered more.
        detail = detail .. string.format(',"code":%s,"text":%s',
          quote(ctx.input:sub(segment.start + 1, math.max(segment._end, first._end))), quote(chosen.text))
      end
      passed[#passed + 1] = '{"first":' .. quote(first.text) .. detail .. "}"
    end
  end
  if #picks == 0 and env.first then
    passed[1] = '{"first":' .. quote(env.first) .. "}"
  end
  -- The first choice before context ranking, so the trial can count what the model fixed and spoiled.
  local from = #picks == 1 and #ctx.input > 1 and ctx:get_property("context_rank_from") or ""
  record(env, "commit", string.format(
    ',"code":%s,"text":%s,"picks":"%s"%s%s%s',
    quote(ctx.input), quote(text), table.concat(picks, ","),
    #picks == 1 and after_number(ctx, text) and ',"after_number":true' or "",
    from ~= "" and ',"moved":' .. quote(from) or "",
    #passed > 0 and ',"passed":[' .. table.concat(passed, ",") .. "]" or ""))
  env.input = ""
end

local function on_update(env, ctx)
  local input = ctx.input
  if input:sub(1, #env.input) ~= env.input then
    -- A client can clear the composition long after the last key.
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

function processor.func(key, env)
  if not key:release() then
    env.key, env.key_ms = key:repr(), rime_api.get_time_ms()
    -- Return drops the segments before committing the raw input.
    local segment = env.key == "Return" and env.engine.context.composition:back()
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
