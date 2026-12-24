local M = {}

---@param scheme Jump.DoublePinyinScheme
---@return fun(syllable: string): string?
function M.encoder(scheme)
  if type(scheme) ~= "table" or type(scheme.final) ~= "table" then
    error("a double-pinyin final map is required", 2)
  end

  scheme = vim.deepcopy(scheme)

  local initials, finals, zero =
    scheme.initial or {}, scheme.final, scheme.zero or {}

  for i, map in ipairs({ initials, finals, zero }) do
    if type(map) ~= "table" then
      error("invalid double-pinyin map", 2)
    end
    local pattern = i == 3 and "^[a-z;][a-z;]$" or "^[a-z;]$"
    for syllable, code in pairs(map) do
      if
        type(syllable) ~= "string"
        or not syllable:match("^[a-z]+$")
        or type(code) ~= "string"
        or not code:match(pattern)
      then
        error("invalid double-pinyin mapping: " .. tostring(syllable), 2)
      end
    end
  end

  return function(syllable)
    local initial = syllable:match("^[zcs]h")
      or syllable:match("^[bpmfdtnlgkhjqxrzcswy]")

    if not initial then
      return zero[syllable]
    end

    local final = finals[syllable:sub(#initial + 1)]
    local first = initials[initial] or (#initial == 1 and initial or nil)

    return first and final and first .. final or nil
  end
end

---@param scheme Jump.DoublePinyinScheme
---@param pinyin fun(char: string, codepoint: integer): string[]
---@return Jump.InputProvider
function M.provider(scheme, pinyin)
  local encode = M.encoder(scheme)

  return {
    codes = function(char, cp)
      local result, seen = {}, {}
      for _, syllable in ipairs(pinyin(char, cp)) do
        local code = encode(syllable)
        if code and not seen[code] then
          result[#result + 1], seen[code] = code, true
        end
      end
      return result
    end,
  }
end

return M
