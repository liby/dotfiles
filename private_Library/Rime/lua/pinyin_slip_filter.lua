local syllables = {
  lue = true, nue = true, -- rime-ice spells these lve and nve.
  -- Protect habitual abbreviations even in the middle of a longer spelling.
  shenm = true, zenm = true, key = true, chli = true, shib = true,
}
for line in io.lines(rime_api.get_user_data_dir() .. "/cn_dicts/8105.dict.yaml") do
  local reading = line:match("^[^#\t]+\t([a-z]+)\t")
  if reading then
    syllables[reading] = true
  end
end

local function is_initial(s)
  return s:match("^[bcdfghjklmnpqrstwxyz]$") or s:match("^[csz]h$")
end

-- The original spelling can use initials at either end. A speculative repair needs full syllables.
local function is_plain(input, full_only)
  local length = #input
  local reached = { [0] = true }
  for _, size in ipairs({ 1, 2 }) do
    -- An initial before a vowel belongs to that syllable (wenit is not w'e'ni't).
    if not full_only and is_initial(input:sub(1, size))
        and not input:sub(size + 1, size + 1):find("[aeiou]") then
      reached[size] = true
    end
  end
  for i = 0, length - 1 do
    if reached[i] then
      if not full_only and i > 0 and is_initial(input:sub(i + 1)) then
        return true
      end
      for size = 1, math.min(6, length - i) do
        if syllables[input:sub(i + 1, i + size)] then
          reached[i + size] = true
        end
      end
    end
  end
  return reached[length]
end

local function corrections(input, full_only)
  local options, seen = {}, { [input] = true }
  local function add(text)
    if seen[text] then return end
    seen[text] = true
    if is_plain(text, full_only) then
      options[#options + 1] = text
    end
  end
  for i = 1, #input - 1 do
    add(input:sub(1, i - 1) .. input:sub(i + 1, i + 1) .. input:sub(i, i) .. input:sub(i + 2))
  end
  if not full_only and #options > 0 then
    return options, true
  end
  for i = 2, #input do
    add(input:sub(1, i - 1) .. input:sub(i + 1))
  end
  for i = 1, #input do
    for letter in ("aeiouhng"):gmatch(".") do
      add(input:sub(1, i) .. letter .. input:sub(i + 1))
    end
  end
  return options, false
end

local filter = {}

function filter.init(env)
  env.page_size = env.engine.schema.config:get_int("menu/page_size")
end

function filter.tags_match(seg, env)
  local input = env.engine.context.input
  return seg:has_tag("abc") and seg.start == 0 and seg._end == #input
    and (#input >= 4 or #input == 3 and input:sub(1, 1) == "u")
    and input:match("^%l+$") ~= nil
end

local function best_correction(env, input, first, full_only)
  if first and first._end >= #input and first.text:find("%a") then return end
  local leading_u = input:sub(1, 1) == "u"
  local spellings, swapped = corrections(input, full_only)
  if #spellings == 0 then return end
  env.pinyin = env.pinyin or Component.Translator(env.engine, "pinyin_slip", "script_translator")
  local segment = env.engine.context.composition:back()
  local best, best_is_phrase
  for _, corrected in ipairs(spellings) do
    local matches = env.pinyin:query(corrected, segment)
    if matches then
      local options, count = {}, 0
      for cand in matches:iter() do
        count = count + 1
        if cand._end < #corrected or count > 20 then
          break
        end
        -- The main speller already found the correction. Preserve its learned order.
        if first and cand.text == first.text then return end
        -- A leading u can turn into an unrelated abbreviation (ujs → 据说).
        if not full_only and count == 1 and not leading_u
            or cand.type == "phrase" and cand.comment:gsub(" ", "") == corrected then
          options[#options + 1] = cand
        end
        if full_only then break end
      end
      if options[1] then
        local phrase = options[1].type ~= "sentence"
        if not best or phrase and not best_is_phrase
            or phrase == best_is_phrase and options[1].quality > best[1].quality then
          best, best_is_phrase = options, phrase
        end
      end
    end
  end
  if not best then return end
  -- A typo can also be a valid abbreviation. Only a swap yielding a dictionary phrase outweighs it.
  if swapped and best_is_phrase then return best, true end
  if not swapped then
    if not best_is_phrase then return end
    -- Consume the original input and keep this alternative out of contextual reranking.
    best[1].type = "pinyin_slip"
    best[1]._end = #input
  end
  return { best[1] }
end

function filter.func(translation, env)
  local next_candidate, state = translation:iter()
  local first = next_candidate(state)
  local input = env.engine.context.input
  local best, promote
  if not is_plain(input) then
    best, promote = best_correction(env, input, first)
  elseif #input <= 10 and first and first.type == "sentence" and first._end == #input then
    -- Limit extra dictionary lookups to short spellings.
    local seen, last_end = {}
    for _ = 1, env.page_size - 1 do
      if not first then break end
      seen[first.text] = true
      last_end = first._end
      yield(first)
      first = next_candidate(state)
    end
    -- Keep every complete match and the first choice for each shorter segment on page one.
    if not first or first._end < #input and first._end == last_end then
      if first then seen[first.text] = true end
      local extra = best_correction(env, input, nil, true)
      if extra and not seen[extra[1].text] then
        best, promote = extra, true
      end
    end
  end
  local added = {}
  if first and not promote then yield(first) end
  if best then
    for i, cand in ipairs(best) do
      if not added[cand.text] then
        added[cand.text] = true
        cand.comment = ""
        yield(cand)
      end
      -- Keep the original abbreviation reachable before the extra homophones.
      if i == 1 and first and promote then yield(first) end
    end
  end
  for cand in next_candidate, state do
    if not added[cand.text] then yield(cand) end
  end
end

return filter
