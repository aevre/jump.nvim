local api = vim.api
local M = {}

---@param needle string
---@param kind Jump.CharKind
---@return string
function M.pattern(needle, kind)
  local literal = "\\C\\V" .. vim.fn.escape(needle, "\\")

  if kind == "t" then
    return "\\m.\\ze" .. literal
  elseif kind == "T" then
    -- Match from the landing column so backward search visits adjacent hits.
    return "\\m\\%(" .. literal .. "\\m\\)\\@<=."
  end

  return literal
end

---@param view Jump.View
---@param pattern string
---@param opts Jump.ResolvedConfig
---@param forward boolean
---@param count integer
---@param wrap boolean
---@param current boolean
---@return Jump.Target?
function M.find(view, pattern, opts, forward, count, wrap, current)
  local first, last = 1, api.nvim_buf_line_count(view.buf)

  if opts.range then
    first, last = opts.range[1], math.min(last, opts.range[2])
  end

  if opts.multi_line == false then
    first, last = math.max(first, view.row + 1), math.min(last, view.row + 1)
  end

  if first > last then
    return nil
  end

  local direction = forward and "" or "b"
  if count == 1 and not wrap then
    local row, col = unpack(
      vim.fn.searchpos(
        pattern,
        direction .. "nW" .. (current and "c" or ""),
        forward and last or first
      )
    )

    if row < first or row > last then
      return nil
    end

    local text = api.nvim_buf_get_lines(view.buf, row - 1, row, false)[1]

    return M.target(view, text, row - 1, col - 1)
  end

  local saved = vim.fn.winsaveview()
  local row, col = 0, 0

  local ok, err = pcall(function()
    for i = 1, count do
      row, col = unpack(
        vim.fn.searchpos(
          pattern,
          direction .. "W" .. (i == 1 and current and "c" or ""),
          forward and last or first
        )
      )
      if wrap and (row < first or row > last) then
        local edge = forward and first or last
        local text = api.nvim_buf_get_lines(view.buf, edge - 1, edge, false)[1]
          or ""
        local cols = vim.str_utf_pos(text)
        api.nvim_win_set_cursor(
          view.win,
          { edge, forward and 0 or (cols[#cols] or 1) - 1 }
        )
        row, col = unpack(
          vim.fn.searchpos(
            pattern,
            direction .. "Wc",
            forward and last or first
          )
        )
      end

      if row < first or row > last then
        return
      end
    end
  end)

  vim.fn.winrestview(saved)

  if not ok then
    error(err, 0)
  end

  if row < first or row > last then
    return nil
  end

  local text = api.nvim_buf_get_lines(view.buf, row - 1, row, false)[1]

  return M.target(view, text, row - 1, col - 1)
end

---@param view Jump.View
---@param text string
---@param row integer
---@param col integer
---@return Jump.Target
function M.target(view, text, row, col)
  return {
    win = view.win,
    buf = view.buf,
    row = row,
    col = col,
    type = "char",
    match = {
      col = col,
      end_col = col + 1 + vim.str_utf_end(text, col + 1),
      kind = "exact",
      score = 0,
      scheme = "literal",
    },
  }
end

---@param view Jump.View
---@param needle string
---@param kind Jump.CharKind
---@param selected Jump.Target
---@param limit integer
---@return Jump.Target[]
function M.visible(view, needle, kind, selected, limit)
  local hits = {}

  for i, text in ipairs(view.lines) do
    local row = view.first + i - 1

    if not view.skip[row] then
      local start = 1

      while #hits < limit - 1 do
        local first, last = text:find(needle, start, true)

        if not first or not last then
          break
        end

        start = last + 1
        local col = first - 1

        if kind == "t" then
          col = first > 1 and first - 2 + vim.str_utf_start(text, first - 1)
            or -1
        elseif kind == "T" then
          col = last
        end

        if
          col >= 0
          and col < #text
          and (row ~= selected.row or col ~= selected.col)
        then
          hits[#hits + 1] = M.target(view, text, row, col)
        end
      end
    end
  end

  return hits
end

return M
