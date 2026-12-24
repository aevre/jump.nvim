local collect = require("jump.core.collect")
local input = require("jump.input")
local motion = require("jump.core.motion")

local function word_kind(char)
  if char:match("^[A-Za-z0-9_]$") then
    return "ascii"
  end

  if input.is_han(vim.fn.char2nr(char)) then
    return "han"
  end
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

local function word(view, row, text, matcher, result, opts)
  local cols = vim.str_utf_pos(text)
  local first, kind

  for i = 1, #cols + 1 do
    local pos = cols[i] or #text + 1
    local next_kind = i <= #cols
        and word_kind(text:sub(pos, (cols[i + 1] or #text + 1) - 1))
      or nil

    if next_kind ~= kind then
      if first then
        local col = opts.word_position == "end" and cols[i - 1] or first
        add_word(result, view, row, text, first, pos - 1, col, matcher, opts)
      end
      kind, first = next_kind, next_kind and pos or nil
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
