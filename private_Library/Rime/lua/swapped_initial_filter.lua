-- Corrects two slips that put a letter on the wrong side of an initial. A u typed before its initial
-- (uxyao → xuyao) leaves input with no candidates, so it is tried only then. The g of a final ng
-- typed one letter late, after the next initial's first letter (shanxgiawen → shangxiawen, zhensghi
-- → zhengshi), still parses through that letter as an abbreviated syllable (山西该文), so its
-- correction is offered first. m and n are left out: shenm and zenm before a g syllable are intended
-- abbreviations (zenmgai → 怎么改), and nng occurs in English words.
local filter = {}

local function delayed_g(input)
  local corrected, count = input:gsub("([aeiouv]n)([bcdfhjklpqrstwxyz])g", "%1g%2")
  return count > 0 and corrected or nil
end

function filter.tags_match(seg, env)
  local input = env.engine.context.input
  return seg:has_tag("abc") and seg.start == 0 and seg._end == #input
    and (input:match("^u[a-z][a-z]+$") ~= nil or delayed_g(input) ~= nil)
end

-- Yields the full-length candidates for the corrected input. With require_reading, a candidate must
-- be a phrase whose dictionary reading, which spelling hints put in the comment, is the corrected
-- input, so no syllable in it is abbreviated. The delayed g needs no such check: its uncorrected input
-- already parses only through an abbreviation, and abbreviations such as zheg for 这个 are often meant.
local function yield_corrected(env, corrected, require_reading)
  env.pinyin = env.pinyin or Component.Translator(env.engine, "swapped_initial", "script_translator")
  local matches = env.pinyin:query(corrected, env.engine.context.composition:back())
  if not matches then return end
  for cand in matches:iter() do
    if cand._end < #corrected then break end
    if not require_reading or cand.type == "phrase" and cand.comment:gsub(" ", "") == corrected then
      cand.comment = ""
      yield(cand)
    end
  end
end

function filter.func(translation, env)
  local input = env.engine.context.input
  local corrected = delayed_g(input)
  if corrected then
    yield_corrected(env, corrected, false)
  elseif translation.exhausted then
    yield_corrected(env, (input:gsub("^u(.)", "%1u")), true)
  end
  for cand in translation:iter() do
    yield(cand)
  end
end

return filter
