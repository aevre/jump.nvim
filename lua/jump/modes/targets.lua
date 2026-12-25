local collect = require("jump.core.collect")
local input = require("jump.input")
local motion = require("jump.core.motion")

local function word_kind(char)
  if input.is_han(vim.fn.char2nr(char)) then
    return "han"
  end

  if vim.fn.matchstr(char, [[\k]]) ~= "" then
    return "keyword"
  end
end

local function pair_map(pairs)
  local map = {}

  for _, pair in ipairs(pairs or {}) do
    local chars = vim.str_utf_pos(pair)
    map[pair:sub(chars[1], chars[2] - 1)] = pair:sub(chars[2])
  end

  return map
end

local function add_word(
  result,
  view,
  row,
  text,
  first,
  last,
  col,
  matcher,
  opts
)
  local match = matcher and collect.best(matcher(text:sub(first, last)))

  if matcher and not match then
    return
  end

  if match then
    match = vim.tbl_extend("force", match, {
      col = match.col + first - 1,
      end_col = match.end_col + first - 1,
    })
  end

  collect.add(result, view, row, col - 1, "word", opts, match)
end

local function add_word_range(
  result,
  view,
  row,
  text,
  cols,
  first,
  after,
  opts,
  matcher
)
  local col = opts.position == "end" and cols[after - 1] or cols[first]

  add_word(
    result,
    view,
    row,
    text,
    cols[first],
    cols[after] or #text + 1,
    col,
    matcher,
    opts
  )
end

local function word(view, row, text, matcher, result, opts)
  local cols = vim.str_utf_pos(text)
  local pairs = pair_map(opts.pairs)
  local i = 1

  while i <= #cols do
    local first = i
    local char = text:sub(cols[i], (cols[i + 1] or #text + 1) - 1)
    local kind = word_kind(char)
    local close = pairs[char]
    local next_char =
      text:sub(cols[i + 1] or #text + 1, (cols[i + 2] or #text + 1) - 1)

    if close and next_char == close then
      add_word_range(result, view, row, text, cols, i, i + 2, opts, matcher)
      i = i + 2
    elseif kind then
      i = i + 1
      while i <= #cols do
        local following = text:sub(cols[i], (cols[i + 1] or #text + 1) - 1)
        if word_kind(following) ~= kind then
          break
        end
        i = i + 1
      end
      add_word_range(result, view, row, text, cols, first, i, opts, matcher)
    else
      i = i + 1
    end
  end
end

local function search(view, row, text, matcher, result, opts)
  if not matcher then
    return
  end

  for _, match in ipairs(matcher(text)) do
    collect.add(result, view, row, match.col, "search", opts, match)
  end
end

local function line(view, row, text, matcher, result, opts, origin)
  if not opts.include_empty and not text:match("%S") then
    return
  end

  if not opts.include_current and view.win == origin and row == view.row then
    return
  end

  local match = matcher and collect.best(matcher(text))

  if not matcher or match then
    collect.add(
      result,
      view,
      row,
      motion.line(text, opts.position),
      "line",
      opts,
      match
    )
  end
end

local collectors = { search = search, word = word, line = line }

---@param mode Jump.Mode
---@param opts Jump.ResolvedConfig
---@param query string
---@return Jump.Target[], Jump.View[], integer
return function(mode, opts, query)
  local origin = vim.api.nvim_get_current_win()
  local views = collect.views(opts)
  local collector = collectors[mode]
  local targets, count = collect.run(
    views,
    opts,
    query,
    function(view, row, text, matcher, result)
      collector(view, row, text, matcher, result, opts, origin)
    end
  )

  return targets, views, count
end
