local M = {}

-- Scan in motion order so counts and repeat use the same ordering as labels.
---@param view Jump.View
---@param needle string
---@param kind Jump.CharKind
---@param repeating boolean
---@param limit integer
---@return Jump.Target[]
function M.targets(view, needle, kind, repeating, limit)
  local targets = {}
  local forward = kind == "f" or kind == "t"
  local till = kind == "t" or kind == "T"
  local step = forward and 1 or -1
  local first = forward and math.max(view.row, view.first)
    or math.min(view.row, view.last - 1)
  local last = forward and view.last - 1 or view.first

  local function scan_row(row)
    if view.skip[row] then
      return
    end

    local text = view.lines[row - view.first + 1]
    local cols = vim.str_utf_pos(text)
    local cursor = row == view.row and view.col or nil
    local start = forward and 1 or #cols

    for i = start, forward and #cols or 1, step do
      local col = cols[i] - 1
      local ending = (cols[i + 1] or #text + 1) - 1
      local land = cols[i - (till and step or 0)]

      if
        land
        and (not cursor or (col - cursor) * step > 0)
        and (not repeating or land - 1 ~= cursor)
        and text:sub(col + 1, ending) == needle
      then
        targets[#targets + 1] = {
          win = view.win,
          buf = view.buf,
          row = row,
          col = land - 1,
          type = "char",
          match = {
            col = col,
            end_col = ending,
            kind = "exact",
            score = 0,
            scheme = "literal",
          },
        }
      end

      if #targets == limit then
        return
      end
    end
  end

  for row = first, last, step do
    scan_row(row)
    if #targets == limit then
      break
    end
  end

  return targets
end

return M
