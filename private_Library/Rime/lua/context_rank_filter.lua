local lead = 4
local habit_weight = 0.5

local filter = {}

function filter.init(env)
  local dir = rime_api.get_user_data_dir() .. "/context_lm/"
  local open, err = package.loadlib(dir .. "context_lm.so", "open_context_lm")
  env.score = open and open(dir .. "gpt2.f32")
  env.page_size = env.engine.schema.page_size
  if not env.score then
    log.warning("context_rank_filter: " .. (err or "cannot load gpt2.f32"))
  end
end

local function use_count(cand)
  local phrase = cand:get_genuine():to_phrase()
  return phrase and math.max(phrase.entry.commit_count, 0) or 0
end

local function rerank(pool, env)
  local first = pool[1]
  if #pool < 2 or first.start ~= 0 or first.text:find("[\1-\127]") then
    return
  end
  local length = utf8.len(first.text)
  if length > 32 then
    return
  end
  local texts, counts = { first.text }, { use_count(first) }
  for i = 2, #pool do
    local cand = pool[i]
    if cand.start == 0 and cand._end == first._end and cand.type ~= "pinyin_slip"
        and not cand.text:find("[\1-\127]") and utf8.len(cand.text) == length then
      -- Once a user has chosen the first word, only another learned word can displace it.
      local uses = use_count(cand)
      if counts[1] == 0 or uses > 0 then
        texts[#texts + 1] = cand.text
        counts[i] = uses
      end
    end
  end
  if #texts < 2 then
    return
  end
  local parts = env.engine.context.commit_history:to_table()
  for i, record in ipairs(parts) do
    parts[i] = record.text
  end
  local history = table.concat(parts)
  if not history:find("%S") then
    return
  end
  -- A longer spelling can reorder the same words. Cache raw scores by text, before bonuses.
  local scores = env.history == history and env.scores or {}
  for _, text in ipairs(texts) do
    if not scores[text] or scores[text] == -math.huge then
      scores = env.score(history, texts)
      env.history, env.scores = history, scores
      break
    end
  end
  if scores[first.text] == -math.huge then
    return
  end
  local best, high = 1
  for i, cand in ipairs(pool) do
    if counts[i] then
      local score = scores[cand.text] + habit_weight * math.log(1 + counts[i])
      if i == 1 then
        high = score + lead
      elseif score > high then
        best, high = i, score
      end
    end
  end
  if best > 1 then
    env.engine.context:set_property("context_rank_from", first.text)
    table.insert(pool, 1, table.remove(pool, best))
  end
end

function filter.tags_match(seg, env)
  -- A lone initial is too ambiguous to rerank.
  return env.score ~= nil and #env.engine.context.input > 1
end

function filter.func(translation, env)
  -- Finish ranking before the first yield so that visible candidates never move.
  env.engine.context:set_property("context_rank_from", "")
  local pool = {}
  for cand in translation:iter() do
    pool[#pool + 1] = cand
    if #pool == env.page_size then break end
  end
  rerank(pool, env)
  for _, cand in ipairs(pool) do
    yield(cand)
  end
  for cand in translation:iter() do
    yield(cand)
  end
end

return filter
