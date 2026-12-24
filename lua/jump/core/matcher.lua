local input = require("jump.input")

local M = {}

local rank = {
  exact = 1,
  prefix = 2,
  substring = 3,
  noncontiguous = 4,
  fuzzy = 5,
}

---@class Jump.MatchToken
---@field literal string
---@field codes string[]

---@class Jump.MatchState
---@field p integer
---@field gaps integer
---@field edit integer
---@field encoded boolean

---@param opts Jump.ResolvedConfig
---@param query string
---@return fun(text: string): Jump.MatchResult[]
function M.compile(opts, query)
  local provider = input.get(opts.input.default)

  query = input.fold(
    provider.query and provider.query(query) or query,
    opts.input.case_sensitive
  )

  local strategies = opts.matcher.rank
  local cache = {} ---@type table<string, string[]>
  local segments = opts.matcher.segmented
      and vim.split(query, "'", { plain = true })
    or { query }

  for _, segment in ipairs(segments) do
    if segment == "" then
      return function()
        return {}
      end
    end
  end

  local length = 0
  local boundary = {} ---@type table<integer, integer>

  for _, segment in ipairs(segments) do
    for j = 1, #segment do
      boundary[length + j] = length + #segment
    end

    length = length + #segment
  end

  query = table.concat(segments)
  local query_next = {} ---@type table<integer, integer>

  for _, p in ipairs(vim.str_utf_pos(query)) do
    query_next[p] = p + vim.str_utf_end(query, p) + 1
  end

  ---@param token Jump.MatchToken
  ---@param state Jump.MatchState
  ---@param can_skip boolean
  ---@param push fun(p: integer, gaps: integer, edit: integer, encoded: boolean)
  local function advance(token, state, can_skip, push)
    local p, gaps, edit, encoded =
      state.p, state.gaps, state.edit, state.encoded

    local stop = boundary[p]
    local rest = query:sub(p, stop)

    if rest:sub(1, #token.literal) == token.literal then
      push(p + #token.literal, gaps, edit, encoded)
    elseif
      opts.matcher.fuzzy
      and edit == 0
      and #query >= 3
      and query_next[p] <= stop + 1
    then
      push(query_next[p], gaps, 1, encoded)
    end

    for _, code in ipairs(token.codes) do
      if code ~= "" and rest:sub(1, #code) == code then
        push(p + #code, gaps, edit, true)
      elseif opts.matcher.partial and code:sub(1, #rest) == rest then
        push(stop + 1, gaps, edit, true)
      end
    end

    if can_skip and gaps < opts.matcher.max_gap then
      push(p, gaps + 1, edit, encoded)
    end
  end

  ---@param tokens Jump.MatchToken[]
  ---@param cols integer[]
  ---@param start integer
  ---@param text_end integer
  ---@return Jump.MatchResult?
  local function match_from(tokens, cols, start, text_end)
    local best ---@type Jump.MatchResult?
    local states = {
      {
        p = 1,
        gaps = 0,
        edit = 0,
        encoded = false,
      },
    } ---@type Jump.MatchState[]

    for i = start, #tokens do
      local next_states, seen = {}, {}
      local function push(p, gaps, edit, encoded)
        if p <= #query then
          -- Merge equivalent states without retaining the pronunciation history.
          local key = p
            .. ":"
            .. gaps
            .. ":"
            .. edit
            .. ":"
            .. tostring(encoded)
          if not seen[key] then
            seen[key] = true
            next_states[#next_states + 1] =
              { p = p, gaps = gaps, edit = edit, encoded = encoded }
          end
          return
        end

        local kind = edit > 0 and "fuzzy"
          or gaps > 0 and "noncontiguous"
          or (
            start == 1 and (i == #tokens and "exact" or "prefix") or "substring"
          )

        local score = strategies[kind] or rank[kind]

        if score ~= false and (not best or score < best.score) then
          best = {
            col = cols[start] - 1,
            end_col = (cols[i + 1] or text_end) - 1,
            kind = kind,
            score = score,
            scheme = encoded and opts.input.default or "literal",
          }
        end
      end

      for _, state in ipairs(states) do
        advance(tokens[i], state, i > start, push)
      end

      if #next_states == 0 then
        break
      end

      states = next_states
    end

    return best
  end

  return function(text)
    local result = {} ---@type Jump.MatchResult[]

    if #text > opts.max_line_bytes then
      return result
    end

    local cols = vim.str_utf_pos(text)
    local tokens = {} ---@type Jump.MatchToken[]
    local text_end = #text + 1

    for i, p in ipairs(cols) do
      local char = text:sub(p, (cols[i + 1] or text_end) - 1)
      local codes = cache[char]

      if not codes then
        codes = provider.codes(char, vim.fn.char2nr(char))
        cache[char] = codes
      end

      tokens[i] = {
        literal = input.fold(char, opts.input.case_sensitive),
        codes = codes,
      }
    end

    for start = 1, #tokens do
      local best = match_from(tokens, cols, start, text_end)

      if best then
        result[#result + 1] = best
      end
    end

    return result
  end
end

return M
