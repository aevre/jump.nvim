local M = {}

local defaults = {
  jump = {
    jumplist = true,
    pos = "start",
    history = false,
    register = false,
    nohlsearch = false,
    autojump = false,
  },
  input = {
    default = "pinyin",
    case_sensitive = false,
  },
  matcher = {
    rank = {},
    max_gap = 0,
    fuzzy = false,
    partial = true,
    segmented = false,
  },
  highlights = {
    match = "Search",
    label = "IncSearch",
    preview = "Visual",
    selected = "CurSearch",
    backdrop = "JumpBackdrop",
  },
  labels = "asdfghjklqwertyuiopzxcvbnm",
  scope = "window",
  exclude = {
    "notify",
    "cmp_menu",
    "noice",
    "flash_prompt",
  },
  direction = "both",
  max_targets = 300,
  max_line_bytes = 2048,
  max_query_bytes = 64,
  preview = true,
  char = {
    scope = "window",
    multi_line = true,
    jump_labels = false,
    backdrop = true,
  },
  treesitter = {},
  search = {
    label_style = "overlay",
    on_no_match = "cancel",
    scope = "windows",
    backdrop = true,
    highlights = {
      label = "JumpSearchLabel",
      preview = "IncSearch",
    },
  },
  word = {
    backdrop = true,
    position = "start",
  },
  line = {
    position = "nonblank",
    label_position = "gutter",
    include_empty = false,
    include_current = true,
  },
}

local user = {}

---@param opts? Jump.Config
function M.setup(opts)
  if opts ~= nil and type(opts) ~= "table" then
    error("expected a configuration table", 2)
  end
  user = vim.deepcopy(opts or {})
end

local function integer(value, min, max)
  return type(value) == "number"
    and value >= min
    and value <= max
    and value % 1 == 0
end

---@param mode Jump.Mode|'char'|'treesitter'
---@param opts? Jump.Options
---@return Jump.ResolvedConfig
function M.get(mode, opts)
  local base, global = vim.deepcopy(defaults), vim.deepcopy(user)
  local mode_defaults, mode_user = base[mode], global[mode] or {}

  base.search, base.word, base.line, base.char = nil, nil, nil, nil
  global.search, global.word, global.line, global.char = nil, nil, nil, nil
  base.treesitter, global.treesitter = nil, nil

  ---@type Jump.ResolvedConfig
  local config = vim.tbl_deep_extend(
    "force",
    base,
    mode_defaults,
    global,
    mode_user,
    vim.deepcopy(opts or {})
  )

  require("jump.input").get(config.input.default)

  if
    mode == "search"
    and config.label_style ~= "overlay"
    and config.label_style ~= "inline"
  then
    error("invalid label_style", 2)
  end

  if
    mode == "search"
    and config.on_no_match ~= "cancel"
    and config.on_no_match ~= "jump"
  then
    error("invalid on_no_match", 2)
  end

  if mode == "char" and type(config.jump_labels) ~= "boolean" then
    error("invalid Char jump_labels", 2)
  end

  if
    mode == "char"
    and config.count ~= nil
    and not integer(config.count, 1, math.huge)
  then
    error("invalid Char count", 2)
  end

  local jump = config.jump

  if not vim.tbl_contains({ "start", "end", "range" }, jump.pos) then
    error("invalid jump.pos", 2)
  end

  if jump.offset ~= nil and not integer(jump.offset, -math.huge, math.huge) then
    error("invalid jump.offset", 2)
  end

  if jump.inclusive ~= nil and type(jump.inclusive) ~= "boolean" then
    error("invalid jump.inclusive", 2)
  end

  if config.scope ~= "window" and config.scope ~= "windows" then
    error("invalid scope", 2)
  end

  if not vim.islist(config.exclude) then
    error("exclude must be a list", 2)
  end

  for _, rule in ipairs(config.exclude) do
    if type(rule) ~= "string" and type(rule) ~= "function" then
      error("exclude entries must be filetypes or functions", 2)
    end
  end

  if
    not vim.tbl_contains({ "both", "forward", "backward" }, config.direction)
  then
    error("invalid direction", 2)
  end

  if not integer(config.max_targets, 1, 10000) then
    error("invalid max_targets", 2)
  end

  if not integer(config.max_line_bytes, 1, 1000000) then
    error("invalid max_line_bytes", 2)
  end

  if not integer(config.max_query_bytes, 1, 256) then
    error("invalid max_query_bytes", 2)
  end

  if not integer(config.matcher.max_gap, 0, 16) then
    error("invalid matcher.max_gap", 2)
  end

  for _, score in pairs(config.matcher.rank) do
    if
      score ~= false
      and not (type(score) == "number" and math.abs(score) < math.huge)
    then
      error("invalid matcher.rank", 2)
    end
  end

  local query = config.query
  if
    query ~= nil
    and (type(query) ~= "string" or #query > config.max_query_bytes)
  then
    error("invalid query", 2)
  end

  local range = config.range
  if
    range
    and not (
      integer(range[1], 1, math.huge) and integer(range[2], range[1], math.huge)
    )
  then
    error("invalid range", 2)
  end

  if
    mode == "line"
    and config.label_position ~= "gutter"
    and config.label_position ~= "right"
    and config.label_position ~= "left"
  then
    error("invalid line label position", 2)
  end

  if
    mode == "line"
    and not integer(config.position, 1, math.huge)
    and not vim.tbl_contains(
      { "first", "nonblank", "middle", "end" },
      config.position
    )
  then
    error("invalid line position", 2)
  end

  if
    mode == "word"
    and config.position ~= "start"
    and config.position ~= "end"
  then
    error("invalid word position", 2)
  end

  if mode == "word" and config.pairs ~= nil then
    if type(config.pairs) ~= "table" then
      error("invalid word pairs", 2)
    end

    for _, pair in ipairs(config.pairs) do
      if type(pair) ~= "string" or #vim.str_utf_pos(pair) ~= 2 then
        error("invalid word pair", 2)
      end
    end
  end

  require("jump.core.label").validate(config.labels)

  return config
end

return M
