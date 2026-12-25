local candidates = require("jump.modes.targets")
local search_labels = require("jump.modes.search_labels")
local label = require("jump.core.label")
local motion = require("jump.core.motion")
local ui = require("jump.ui")
local M = {}
local active = false

local function read_key()
  local ok, raw = pcall(vim.fn.getcharstr)

  if not ok then
    if raw == "Keyboard interrupt" then
      return nil
    end
    error(raw, 0)
  end

  if not active or raw == "" then
    return nil
  end

  if raw == "\127" then
    return "<bs>", raw
  end

  local key = vim.fn.keytrans(raw)

  if key:sub(1, 1) == "<" then
    key = key:lower()
  end

  if key == "<esc>" or key == "<c-c>" then
    return nil
  end

  return key, raw
end

local function is_backspace(key)
  return key == "<bs>" or key == "<c-h>"
end

local function is_query_key(key, raw)
  return raw
    and (key == raw or key == "<space>" or key == "<lt>")
    and not raw:find("%c")
end

local function label_match(targets, prefix)
  for _, target in ipairs(targets) do
    if target.label == prefix then
      return target, true
    end

    if target.label and target.label:sub(1, #prefix) == prefix then
      return nil, true
    end
  end

  return nil, false
end

local function choose(targets, opts, status, allow_back, backdrop, accept_first)
  local prefix = ""

  while #targets > 0 do
    local target = label_match(targets, prefix)

    if target then
      return target
    end

    ui.show(targets, prefix, status .. "  " .. prefix, opts, backdrop)

    local key = read_key()
    if not key then
      return nil
    end

    if is_backspace(key) then
      if prefix == "" and allow_back then
        return nil, true
      end

      prefix = prefix:sub(1, -2)
    elseif key == "<cr>" and accept_first then
      return targets[1]
    elseif key:match("^[a-zA-Z0-9]$") then
      local _, valid = label_match(targets, prefix .. key)

      if valid then
        prefix = prefix .. key
      end
    end
  end
end

local function query_loop(mode, opts)
  local query = opts.query or ""
  local targets, views, count = candidates(mode, opts, query)
  local search = mode == "search"
  local previous, labeled = {}, nil
  local status = search and "Search"
    or mode == "word" and "Word filter"
    or "Line filter"

  while true do
    if search and query ~= "" and count == 0 then
      return nil
    end

    if query ~= "" and opts.jump.autojump and count == 1 then
      return targets[1], query
    end

    local backdrop = opts.backdrop and views or nil

    if not search then
      label.assign(targets, opts.labels)
    elseif targets ~= labeled and #targets > 0 then
      previous = search_labels(targets, views, opts, query, previous)
      labeled = targets
    end

    local hint = search and count > 0 and "  <Tab>: labels" or ""
    ui.show(targets, "", status .. "  " .. query .. hint, opts, backdrop)
    local key, raw = read_key()

    if not key then
      return nil
    end

    local next_query

    if is_backspace(key) then
      local cols = vim.str_utf_pos(query)
      next_query = query:sub(1, (cols[#cols] or 1) - 1)
    elseif key == "<cr>" and search then
      return targets[1], query
    elseif (key == "<tab>" and search) or (key == "<cr>" and not search) then
      if #targets > 0 then
        local pick = search and vim.deepcopy(targets) or targets

        if search then
          label.assign(pick, opts.labels)
        end

        local target, back = choose(pick, opts, "Label", true, backdrop, search)
        if not back then
          return target, query
        end
      end
    elseif raw and is_query_key(key, raw) then
      local target = search and label_match(targets, key)

      if target then
        return target, query
      end

      if #query + #raw <= opts.max_query_bytes then
        next_query = query .. raw
      end
    end

    if next_query then
      local next_targets, next_views, next_count =
        candidates(mode, opts, next_query)

      if
        search
        and opts.on_no_match == "jump"
        and query ~= ""
        and #next_query > #query
        and next_count == 0
      then
        return targets[1], query
      end

      query = next_query
      targets, views, count = next_targets, next_views, next_count
    end
  end
end

---@param mode Jump.Mode
---@param opts Jump.ResolvedConfig
function M.run(mode, opts)
  if active then
    return nil, "jump.nvim: a session is already active"
  end

  active = true
  local ok, result, query = xpcall(function()
    if mode == "search" or opts.filter or (opts.query and opts.query ~= "") then
      return query_loop(mode, opts)
    end

    local targets, views, count = candidates(mode, opts, "")

    if opts.jump.autojump and count == 1 then
      return targets[1]
    end

    label.assign(targets, opts.labels)

    local target = choose(
      targets,
      opts,
      mode == "word" and "Word" or "Line",
      false,
      opts.backdrop and views or nil
    )
    return target
  end, debug.traceback)

  active = false
  ui.clear()

  if not ok then
    error(result, 0)
  end

  if result and motion.jump(result, opts, query) then
    return result
  end
end

local last_char ---@type { kind: Jump.CharKind, needle: string }?
local opposite = { f = "F", F = "f", t = "T", T = "t" } ---@type table<Jump.CharKind, Jump.CharKind>

---@param kind Jump.CharKey
---@param opts Jump.ResolvedConfig
function M.char(kind, opts)
  local mode = vim.fn.mode(true)
  if mode ~= "n" and mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    return nil, "jump.nvim: Char requires Normal or Visual mode"
  end
  if active then
    return nil, "jump.nvim: a session is already active"
  end

  local api = vim.api
  local count = opts.count or (vim.v.count > 0 and vim.v.count or nil)
  local repeating = kind == ";" or kind == ","
  local previous = last_char
  local origin, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()

  active = true
  local view, needle
  local motion_kind ---@type Jump.CharKind
  local ok, target = xpcall(function()
    if kind == ";" or kind == "," then
      if not previous then
        return nil
      end
      needle = previous.needle
      motion_kind = kind == "," and opposite[previous.kind] or previous.kind
    else
      local key, raw = read_key()
      if not key or not raw or not is_query_key(key, raw) then
        return nil
      end
      ---@cast kind Jump.CharKind
      needle, motion_kind = raw, kind
    end

    if
      api.nvim_get_current_win() ~= origin
      or api.nvim_get_current_buf() ~= buf
    then
      return nil
    end

    local scan = vim.tbl_extend("force", opts, { scope = "window" })

    if opts.multi_line == false then
      local row = api.nvim_win_get_cursor(0)[1]
      scan.range = { row, row }
    end

    view = require("jump.core.collect").views(scan)[1]

    local targets = require("jump.modes.char").targets(
      view,
      needle,
      motion_kind,
      repeating,
      count or (repeating and 1 or opts.max_targets)
    )

    if count or repeating then
      return targets[count or 1]
    end

    label.assign(targets, opts.labels)

    local selected = choose(
      targets,
      opts,
      "Char " .. motion_kind .. needle,
      false,
      opts.backdrop and { view } or nil,
      true
    )

    return selected
  end, debug.traceback)

  active = false

  ui.clear()

  if not ok then
    error(target, 0)
  end

  if
    not target
    or not view
    or api.nvim_get_current_win() ~= view.win
    or api.nvim_get_current_buf() ~= view.buf
    or api.nvim_buf_get_changedtick(view.buf) ~= view.tick
  then
    return nil
  end

  if opts.jump.jumplist and target.row ~= view.row then
    vim.cmd.normal({ args = { "m'" }, bang = true })
  end

  api.nvim_win_set_cursor(view.win, { target.row + 1, target.col })

  if not repeating then
    last_char = { kind = motion_kind, needle = needle }
  end

  return target
end

---@param targets Jump.Target[]
---@param opts Jump.ResolvedConfig
---@param select_target fun(target: Jump.Target): boolean
local function choose_node(targets, opts, select_target)
  if #targets == 0 then
    return false
  end

  local index, prefix = 1, ""
  local current = targets[index]
  if not select_target(current) then
    return false
  end

  while true do
    ui.show(targets, prefix, "Tree-sitter  " .. prefix, opts)
    local key = read_key()

    if not key then
      return false
    elseif key == "<cr>" then
      return true
    elseif key == ";" or key == "," then
      local step = key == ";" and 1 or -1
      index = (index - 1 + step) % #targets + 1
      prefix = ""

      if not select_target(targets[index]) then
        return false
      end
    elseif is_backspace(key) then
      prefix = prefix:sub(1, -2)
    else
      local target, valid = label_match(targets, prefix .. key)

      if target then
        return select_target(target)
      elseif valid then
        prefix = prefix .. key
      end
    end
  end
end

---@param opts Jump.ResolvedConfig
---@return boolean, string?
function M.treesitter(opts)
  local mode = vim.fn.mode(true)

  if mode ~= "n" and mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    return false,
      "jump.nvim: Tree-sitter selection requires Normal or Visual mode"
  end

  if active then
    return false, "jump.nvim: a session is already active"
  end

  local api = vim.api
  local ts = require("jump.modes.treesitter")
  local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
  local tick = api.nvim_buf_get_changedtick(buf)
  local original_view = vim.fn.winsaveview()
  local anchor = vim.fn.getpos("v")
  local first, last = vim.fn.getpos("'<"), vim.fn.getpos("'>")
  local previewed = false

  local function same_context()
    return api.nvim_get_current_win() == win
      and api.nvim_get_current_buf() == buf
      and api.nvim_buf_get_changedtick(buf) == tick
  end

  local function select_target(target)
    local range = target.node_range

    if
      not range
      or not same_context()
      or vim.fn.mode(true) ~= (previewed and "v" or mode)
    then
      return false
    end

    previewed = true
    ts.select(win, buf, range)

    return true
  end

  active = true
  local ok, accepted, reason = xpcall(function()
    local targets, err = ts.targets(win, opts.max_targets)

    if not targets then
      return false, err
    end

    label.assign(targets, opts.labels)

    return choose_node(targets, opts, select_target)
  end, debug.traceback)

  active = false

  if
    previewed
    and (not ok or not accepted)
    and same_context()
    and vim.fn.mode() == "v"
  then
    vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })

    if mode ~= "n" then
      vim.fn.setpos(".", anchor)
      vim.cmd.normal({ args = { mode }, bang = true })
    end

    vim.fn.winrestview(original_view)
    vim.fn.setpos("'<", first)
    vim.fn.setpos("'>", last)
  end
  ui.clear()

  if not ok then
    return false, tostring(accepted)
  end

  return accepted, reason
end

function M.cancel()
  if not active then
    return false
  end

  ui.clear()
  -- Wake up getcharstr() so the current session runs its normal cleanup.
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "in", false)

  return true
end

return M
