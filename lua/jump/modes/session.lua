local candidates = require("jump.modes.targets")
local search_labels = require("jump.modes.search_labels")
local label = require("jump.core.label")
local motion = require("jump.core.motion")
local ui = require("jump.ui")
local M = {}
local active = false
local char_visible = false

local function clear_char()
  if char_visible then
    char_visible = false
    ui.clear()

    return true
  end

  return false
end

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

---@param resolve? fun(targets: Jump.Target[]): Jump.Target[]
local function query_loop(mode, opts, resolve)
  local query = opts.query or ""
  local targets, views, count = candidates(mode, opts, query)
  local search = mode == "search"
  local previous, labeled = {}, nil
  local status = resolve and "Tree-sitter Search"
    or search and "Search"
    or mode == "word" and "Word filter"
    or "Line filter"

  while true do
    if search and not resolve and query ~= "" and count == 0 then
      return nil
    end

    if not resolve and query ~= "" and opts.jump.autojump and count == 1 then
      return targets[1], query
    end

    local backdrop = opts.backdrop and views or nil

    if not search then
      label.assign(targets, opts.labels)
    elseif not resolve and targets ~= labeled and #targets > 0 then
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
      if not resolve then
        return targets[1], query
      end
      local nodes = resolve(targets)
      if nodes[1] then
        return nodes[1], query
      end
    elseif (key == "<tab>" and search) or (key == "<cr>" and not search) then
      local pick = resolve and resolve(targets)
        or search and vim.deepcopy(targets)
        or targets
      if #pick > 0 then
        if search then
          label.assign(pick, opts.labels)
        end

        local target, back = choose(pick, opts, "Label", true, backdrop, search)
        if not back then
          return target, query
        end
      end
    elseif raw and is_query_key(key, raw) then
      local target = search and not resolve and label_match(targets, key)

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
        and not resolve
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

  clear_char()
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

---@type { kind: Jump.CharKind, needle: string, win: integer, buf: integer, tick: integer, row: integer, col: integer, mode: string }?
local last_char

local function at_char_landing()
  local previous = last_char
  local api = vim.api

  if
    not previous
    or api.nvim_get_current_win() ~= previous.win
    or api.nvim_get_current_buf() ~= previous.buf
    or api.nvim_buf_get_changedtick(previous.buf) ~= previous.tick
    or vim.fn.mode(true) ~= previous.mode
  then
    return false
  end

  local cursor = api.nvim_win_get_cursor(previous.win)

  return cursor[1] == previous.row and cursor[2] == previous.col
end

local char_group =
  vim.api.nvim_create_augroup("jump.nvim.char", { clear = true })

vim.api.nvim_create_autocmd({ "CursorMoved", "ModeChanged", "TextChanged" }, {
  group = char_group,
  callback = function()
    if not active and char_visible and not at_char_landing() then
      clear_char()
    end
  end,
})

vim.api.nvim_create_autocmd({ "WinLeave", "BufLeave", "InsertEnter" }, {
  group = char_group,
  callback = function()
    clear_char()
  end,
})

vim.on_key(function(key)
  if key == vim.keycode("<Esc>") and char_visible then
    -- Redraw outside the input callback.
    local previous = last_char
    vim.schedule(function()
      if not active and last_char == previous then
        clear_char()
      end
    end)
  end
end, vim.api.nvim_create_namespace("jump.nvim.char"))

local function scan_opts(opts, row)
  local scan = vim.tbl_extend("force", opts, { scope = "window" })

  if opts.multi_line == false then
    local range = opts.range or { row, row }
    scan.range = { math.max(row, range[1]), math.min(row, range[2]) }
  end

  return scan
end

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
  local char = require("jump.modes.char")
  local collect = require("jump.core.collect")
  local count = opts.count or (vim.v.count > 0 and vim.v.count or nil)
  local previous = last_char
  local continuing = char_visible and at_char_landing()
  local macro = vim.fn.reg_executing() ~= ""
  local repeating = kind == ";"
    or kind == ","
    or (
      continuing
      and previous
      and not macro
      and kind:lower() == previous.kind:lower()
    )

  if repeating and not previous then
    return nil
  end

  if not repeating or not continuing then
    clear_char()
  end

  local cursor = api.nvim_win_get_cursor(0)
  local scan = scan_opts(opts, cursor[1])
  local view = collect.views(scan)[1]
  local motion_kind = repeating and previous and previous.kind or kind
  ---@cast motion_kind Jump.CharKind
  local needle = repeating and previous and previous.needle or nil
  local dismissed = false
  local forward = motion_kind == "f" or motion_kind == "t"
  local alphabet = opts.labels:gsub(
    "[hjkliardc" .. motion_kind:lower() .. motion_kind:upper() .. "]",
    ""
  )

  local picking = not repeating
    and opts.jump_labels
    and not count
    and not macro
    and vim.fn.reg_recording() == ""

  local function valid()
    return api.nvim_get_current_win() == view.win
      and api.nvim_get_current_buf() == view.buf
      and api.nvim_buf_get_changedtick(view.buf) == view.tick
  end

  local function reverse(key)
    return key == "," or key == motion_kind:upper()
  end

  local function land(target)
    local row, col = unpack(api.nvim_win_get_cursor(view.win))

    if opts.jump.jumplist and target.row + 1 ~= row then
      vim.cmd.normal({ args = { "m'" }, bang = true })
    end

    if target.row + 1 ~= row or target.col ~= col then
      api.nvim_win_set_cursor(view.win, { target.row + 1, target.col })
      if vim.fn.foldclosed(target.row + 1) ~= -1 then
        vim.cmd.normal({ args = { "zv" }, bang = true })
      end
    end
  end

  local function paint(target, text, prefix)
    local display = collect.views(scan)[1]
    local hits =
      char.visible(display, text, motion_kind, target, opts.max_targets)
    local pattern = char.pattern(text, motion_kind)
    local function visible_hit(candidate)
      if candidate then
        for i, hit in ipairs(hits) do
          if hit.row == candidate.row and hit.col == candidate.col then
            return i
          end
        end
      end
    end

    local preview = visible_hit(
      char.find(view, pattern, scan, forward, 1, true, false)
    ) or visible_hit(
      char.find(view, pattern, scan, not forward, 1, true, false)
    )

    if preview then
      table.insert(hits, 1, table.remove(hits, preview))
    end

    if picking and #alphabet >= 2 then
      label.assign(hits, alphabet)
    elseif picking and #alphabet == 1 and hits[1] then
      hits[1].label = alphabet
    end

    hits[#hits + 1] = target
    local display_opts = vim.tbl_extend("force", opts, {
      preview = opts.preview and preview ~= nil,
      highlights = vim.tbl_extend("force", opts.highlights, {
        selected = motion_kind:lower() == "f" and opts.highlights.label
          or opts.highlights.match,
      }),
    })

    ui.show(
      hits,
      prefix,
      "Char " .. motion_kind .. text,
      display_opts,
      opts.backdrop and { display } or nil
    )

    return hits
  end

  active = true
  local ok, target = xpcall(function()
    if not needle then
      if opts.backdrop then
        local preview = vim.tbl_extend("force", view, {
          first = forward and math.max(view.first, view.row) or view.first,
          last = not forward and math.min(view.last, view.row + 1) or view.last,
        })
        local text = view.lines[view.row - view.first + 1]

        if text then
          if forward then
            preview.first_col = view.col < #text
                and view.col + 1 + vim.str_utf_end(text, view.col + 1)
              or #text
          else
            preview.last_col = view.col
          end
        end

        ui.show({}, "", "Char " .. motion_kind, opts, { preview })
      end
      local key, raw = read_key()

      if not key or not raw or not is_query_key(key, raw) or not valid() then
        return nil
      end

      needle = raw
    end

    local pattern = char.pattern(needle, motion_kind)
    local function step(back, n, wrap, current)
      local next_target =
        char.find(view, pattern, scan, forward ~= back, n, wrap, current)

      if next_target then
        land(next_target)
      end

      return next_target
    end

    local selected = step(
      repeating and reverse(kind) or false,
      count or 1,
      not not repeating,
      not repeating and motion_kind:lower() == "t"
    )

    if not selected then
      return nil
    end
    local prefix = ""
    while picking and valid() do
      local hits = paint(selected, needle, prefix)
      if opts.jump.autojump and #hits == 1 then
        break
      end

      local key = read_key()

      if not valid() or not key then
        dismissed = true
        break
      end

      if key == "<cr>" then
        break
      end

      if key == ";" or key == "," or key:lower() == motion_kind:lower() then
        selected = step(reverse(key), 1, true, false) or selected
        prefix = ""
      else
        local chosen, partial = label_match(hits, prefix .. key)

        if chosen then
          chosen.label = nil
          land(chosen)
          selected = chosen
          break
        end

        prefix = partial and prefix .. key or ""
      end
    end

    if valid() then
      local landed = api.nvim_win_get_cursor(view.win)
      last_char = {
        kind = motion_kind,
        needle = needle,
        win = view.win,
        buf = view.buf,
        tick = view.tick,
        row = landed[1],
        col = landed[2],
        mode = mode,
      }
    end

    return selected
  end, debug.traceback)
  if not ok then
    active = false
    char_visible = false
    ui.clear()
    error(target, 0)
  end

  if target and needle and valid() and not dismissed then
    picking = false
    char_visible = true
    paint(target, needle, "")
  elseif dismissed or not continuing or not repeating then
    char_visible = false
    ui.clear()
  end

  active = false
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

  clear_char()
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

---@param opts Jump.ResolvedConfig
---@return Jump.Target?, string?
function M.treesitter_search(opts)
  if active then
    return nil, "jump.nvim: a session is already active"
  end

  local api = vim.api
  local mode = vim.fn.mode(true)

  if mode ~= "n" and mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    return nil,
      "jump.nvim: Tree-sitter selection requires Normal or Visual mode"
  end

  local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
  local parser, err = vim.treesitter.get_parser(buf)

  if not parser then
    return nil, err or "jump.nvim: no Tree-sitter parser for current buffer"
  end

  local tick = api.nvim_buf_get_changedtick(buf)
  local function valid()
    return api.nvim_get_current_win() == win
      and api.nvim_get_current_buf() == buf
      and api.nvim_buf_get_changedtick(buf) == tick
      and vim.fn.mode(true) == mode
  end

  local ts = require("jump.modes.treesitter")
  clear_char()
  active = true

  local ok, result = xpcall(function()
    return query_loop("search", opts, function(targets)
      return valid() and ts.search_targets(parser, targets) or {}
    end)
  end, debug.traceback)

  active = false
  ui.clear()

  if not ok then
    return nil, tostring(result)
  end

  if result and result.node_range and valid() then
    ts.select(win, buf, result.node_range)
    return result
  end
end

function M.cancel()
  if not active then
    return clear_char()
  end

  ui.clear()
  -- Wake up getcharstr() so the current session runs its normal cleanup.
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "in", false)

  return true
end

return M
