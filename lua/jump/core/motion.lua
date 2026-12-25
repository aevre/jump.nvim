local api = vim.api
local M = {}

---@param text string
---@param position 'first'|'nonblank'|'middle'|integer
---@return integer Byte column.
function M.line(text, position)
  if position == "first" then
    return 0
  end

  if position == "nonblank" then
    return (text:find("%S") or 1) - 1
  end

  local cols = vim.str_utf_pos(text)

  if position == "end" then
    return (cols[#cols] or 1) - 1
  end

  local index = type(position) == "number" and position
    or math.floor((#cols + 1) / 2)

  return (cols[math.min(index, #cols)] or 1) - 1
end

---@param inclusive? boolean
local function set_range_selection(inclusive)
  if inclusive == nil then
    return
  end
  local previous = vim.o.selection
  local desired = inclusive and "inclusive" or "exclusive"
  if previous == desired then
    return
  end

  vim.o.selection = desired
  api.nvim_create_autocmd("ModeChanged", {
    pattern = "v:*",
    once = true,
    callback = function()
      if vim.o.selection == desired then
        vim.o.selection = previous
      end
    end,
  })
end

---@param t Jump.Target
---@param match Jump.MatchResult
---@param text string
---@param inclusive? boolean
local function select_range(t, match, text, inclusive)
  local mode = vim.fn.mode()

  if mode == "v" or mode == "V" or mode == "\22" then
    vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })
  end

  local row = t.row + 1

  api.nvim_win_set_cursor(t.win, {
    row,
    match.col,
  })

  vim.cmd.normal({
    args = { "v" },
    bang = true,
  })

  set_range_selection(inclusive)

  local cols = vim.str_utf_pos(text)
  local last = vim.fn.charidx(text, match.end_col - 1)

  if vim.o.selection == "exclusive" then
    last = last + 1
  end

  api.nvim_win_set_cursor(t.win, { row, (cols[last + 1] or #text + 1) - 1 })
end

---@param t Jump.Target
---@param jump Jump.MotionOptions
---@param match? Jump.MatchResult
---@param text string
---@return integer
local function destination_col(t, jump, match, text)
  local col = t.col
  local cols = vim.str_utf_pos(text)
  local offset = jump.offset

  if jump.pos == "end" and match then
    if match.end_col > match.col then
      col = (cols[vim.fn.charidx(text, match.end_col - 1) + 1] or 1) - 1
    end

    if offset == nil then
      local cursor = api.nvim_win_get_cursor(t.win)
      local row = t.row + 1
      if row < cursor[1] or (row == cursor[1] and col < cursor[2]) then
        offset = 1
      end
    end
  end

  if jump.pos == "range" or not offset or offset == 0 or #cols == 0 then
    return col
  end

  local index = vim.fn.charidx(text, col) + 1 + offset

  return cols[math.max(1, math.min(#cols, index))] - 1
end

---@param opts Jump.ResolvedConfig
---@param query? string
local function update_search(opts, query)
  local jump = opts.jump

  if query and query ~= "" and (jump.history or jump.register) then
    local pattern = (opts.input.case_sensitive and "\\C" or "\\c")
      .. "\\V"
      .. vim.fn.escape(query, "\\")

    if jump.register then
      vim.fn.setreg("/", pattern)
    end

    if jump.history then
      vim.fn.histadd("search", pattern)
    end
  end

  if jump.nohlsearch then
    vim.cmd.nohlsearch()
  end
end

---@param t Jump.Target
---@param opts Jump.ResolvedConfig
---@param query? string
function M.jump(t, opts, query)
  if
    not api.nvim_win_is_valid(t.win) or api.nvim_win_get_buf(t.win) ~= t.buf
  then
    return false
  end

  local jump = opts.jump

  if jump.jumplist then
    vim.cmd.normal({ args = { "m'" }, bang = true })
  end

  api.nvim_set_current_win(t.win)

  if
    not api.nvim_win_is_valid(t.win)
    or api.nvim_get_current_win() ~= t.win
    or api.nvim_win_get_buf(t.win) ~= t.buf
  then
    return false
  end

  local row = t.row + 1
  local match = t.type == "search" and t.match or nil
  local text = ""

  if (match and jump.pos ~= "start") or (jump.offset and jump.offset ~= 0) then
    text = api.nvim_buf_get_lines(t.buf, t.row, row, false)[1] or ""
  end

  if jump.pos == "range" and match and match.end_col > match.col then
    select_range(t, match, text, jump.inclusive)
  else
    api.nvim_win_set_cursor(
      t.win,
      { row, destination_col(t, jump, match, text) }
    )
  end

  update_search(opts, query)

  return true
end

return M
