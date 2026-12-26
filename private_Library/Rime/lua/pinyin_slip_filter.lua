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

-- Allow an initial at either end of a full spelling.
local function is_plain(input)
  local length = #input
  local reached = { [0] = true }
  for _, size in ipairs({ 1, 2 }) do
    -- An initial before a vowel belongs to that syllable (wenit is not w'e'ni't).
    if is_initial(input:sub(1, size)) and not input:sub(size + 1, size + 1):find("[aeiou]") then
      reached[size] = true
    end
  end
  for i = 0, length - 1 do
    if reached[i] then
      if i > 0 and is_initial(input:sub(i + 1)) then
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

local function corrections(input)
  local options, seen = {}, {}
  local function add(text)
    if seen[text] then return end
    seen[text] = true
    if is_plain(text) then
      options[#options + 1] = text
    end
  end
  for i = 1, #input - 1 do
    add(input:sub(1, i - 1) .. input:sub(i + 1, i + 1) .. input:sub(i, i) .. input:sub(i + 2))
  end
  if #options > 0 then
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

function filter.tags_match(seg, env)
  local input = env.engine.context.input
  return seg:has_tag("abc") and seg.start == 0 and seg._end == #input
    and (#input >= 4 or #input == 3 and input:sub(1, 1) == "u")
    and input:match("^%l+$") ~= nil and not is_plain(input)
end

local function best_correction(env, input, first)
  if first and first._end >= #input and first.text:find("%a") then return end
  local leading_u = input:sub(1, 1) == "u"
  local spellings, swapped = corrections(input)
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
        if count == 1 and not leading_u
            or cand.type == "phrase" and cand.comment:gsub(" ", "") == corrected then
          options[#options + 1] = cand
        end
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
    -- A length-changing repair must consume the original spelling and stay out of reranking.
    best[1].type = "pinyin_slip"
    best[1]._end = #input
  end
  return { best[1] }
end

function filter.func(translation, env)
  local next_candidate, state = translation:iter()
  local first = next_candidate(state)
  local best, promote = best_correction(env, env.engine.context.input, first)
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
