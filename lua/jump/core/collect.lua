local api = vim.api

local M = {}

local function excluded(win, buf, rules)
  local filetype = vim.bo[buf].filetype

  for _, rule in ipairs(rules) do
    if rule == filetype or (type(rule) == "function" and rule(win)) then
      return true
    end
  end

  return false
end

---@param opts Jump.ResolvedConfig
---@return Jump.View[]
function M.views(opts)
  local origin = api.nvim_get_current_win()
  local wins = opts.scope == "windows" and api.nvim_tabpage_list_wins(0)
    or { origin }
  local views = {}

  for _, win in ipairs(wins) do
    local buf = api.nvim_win_get_buf(win)

    local config = api.nvim_win_get_config(win)
    local eligible = win == origin
      or (
        config.relative == ""
        and config.focusable
        and vim.bo[buf].buftype == ""
      )

    if
      eligible
      and (opts.scope == "window" or not excluded(win, buf, opts.exclude))
    then
      local cursor = api.nvim_win_get_cursor(win)

      local bounds = api.nvim_win_call(win, function()
        local lo, hi = vim.fn.line("w0") - 1, vim.fn.line("w$")

        if opts.range then
          lo, hi = math.max(lo, opts.range[1] - 1), math.min(hi, opts.range[2])
        end

        local hidden = {}

        for row = lo, hi - 1 do
          hidden[row] = vim.fn.foldclosed(row + 1) ~= -1
        end

        return { first = lo, last = hi, skip = hidden }
      end)

      local first, last, skip = bounds.first, bounds.last, bounds.skip

      views[#views + 1] = {
        win = win,
        buf = buf,
        first = first,
        last = last,
        skip = skip,
        row = cursor[1] - 1,
        col = cursor[2],
        tick = api.nvim_buf_get_changedtick(buf),
        lines = first < last
            and api.nvim_buf_get_lines(buf, first, last, false)
          or {},
      }
    end
  end

  return views
end

---@param opts Jump.ResolvedConfig
---@param query string
---@return fun(text: string): Jump.MatchResult[]
function M.matcher(opts, query)
  local match = opts.match

  if match then
    return function(text)
      return match(text, query, opts)
    end
  end

  return require("jump.core.matcher").compile(opts, query)
end

function M.in_direction(view, row, col, direction)
  local delta = row == view.row and col - view.col or row - view.row

  return direction == "both"
    or (direction == "forward" and delta > 0)
    or (direction == "backward" and delta < 0)
end

---@param targets Jump.Target[]
---@param view Jump.View
---@param row integer
---@param col integer
---@param mode Jump.Mode
---@param opts Jump.ResolvedConfig
---@param match? Jump.MatchResult
function M.add(targets, view, row, col, mode, opts, match)
  if not M.in_direction(view, row, col, opts.direction) then
    return
  end

  targets[#targets + 1] = {
    win = view.win,
    buf = view.buf,
    row = row,
    col = col,
    type = mode,
    match = match,
  }
end

---@param views Jump.View[]
---@param opts Jump.ResolvedConfig
---@param query string
---@param collector fun(view: Jump.View, row: integer, text: string, match: (fun(text: string): Jump.MatchResult[])?, targets: Jump.Target[])
---@return Jump.Target[], integer
function M.run(views, opts, query, collector)
  local match = query ~= "" and M.matcher(opts, query) or nil
  local targets = {}
  local by_win = {}
  local origin = api.nvim_get_current_win()

  for _, view in ipairs(views) do
    by_win[view.win] = view

    for i, text in ipairs(view.lines) do
      local row = view.first + i - 1
      if not view.skip[row] then
        collector(view, row, text, match, targets)
      end
    end
  end

  table.sort(targets, function(a, b)
    local as, bs =
      a.match and a.match.score or 0, b.match and b.match.score or 0

    if as ~= bs then
      return as < bs
    end

    if a.win == origin and b.win ~= origin then
      return true
    end

    if b.win == origin and a.win ~= origin then
      return false
    end

    local va, vb = by_win[a.win], by_win[b.win]
    local ad, bd = math.abs(a.row - va.row), math.abs(b.row - vb.row)

    if ad ~= bd then
      return ad < bd
    end

    ad, bd = math.abs(a.col - va.col), math.abs(b.col - vb.col)

    if ad ~= bd then
      return ad < bd
    end

    if a.win ~= b.win then
      return a.win < b.win
    end

    if a.row ~= b.row then
      return a.row < b.row
    end

    return a.col < b.col
  end)

  local count = #targets
  for i = count, opts.max_targets + 1, -1 do
    targets[i] = nil
  end

  return targets, count
end

---@param matches Jump.MatchResult[]
---@return Jump.MatchResult?
function M.best(matches)
  local best

  for _, m in ipairs(matches) do
    if not best or m.score < best.score then
      best = m
    end
  end

  return best
end
return M
