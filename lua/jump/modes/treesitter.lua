local api = vim.api
local M = {}

---@param win integer
---@param limit integer
---@return Jump.Target[]?, string?
function M.targets(win, limit)
  local buf = api.nvim_win_get_buf(win)
  local cursor = api.nvim_win_get_cursor(win)
  local tick = api.nvim_buf_get_changedtick(buf)
  local parser, err = vim.treesitter.get_parser(buf)

  if not parser then
    return nil, err or "jump.nvim: no Tree-sitter parser for current buffer"
  end

  parser:parse()

  local node =
    vim.treesitter.get_node({ bufnr = buf, pos = { cursor[1] - 1, cursor[2] } })

  local targets, seen = {}, {}

  while node and #targets < limit do
    local sr, sc, er, ec = node:range()
    local key = table.concat({ sr, sc, er, ec }, ":")

    if (sr ~= er or sc < ec) and not seen[key] then
      seen[key] = true
      targets[#targets + 1] = {
        win = win,
        buf = buf,
        row = cursor[1] - 1,
        col = cursor[2],
        type = "treesitter",
        node_range = { sr, sc, er, ec },
      }
    end

    node = node:parent()
  end

  if api.nvim_buf_get_changedtick(buf) ~= tick then
    return nil, "jump.nvim: buffer changed during Tree-sitter parsing"
  end

  return targets
end

---@param win integer
---@param buf integer
---@param range [integer, integer, integer, integer]
function M.select(win, buf, range)
  local sr, sc, er, ec = unpack(range)
  local exclusive = vim.o.selection == "exclusive"
  local eof = er == api.nvim_buf_line_count(buf)

  if ec == 0 and (not exclusive or eof) then
    er = er - 1
    ec = #(api.nvim_buf_get_lines(buf, er, er + 1, false)[1] or "")
  elseif not exclusive then
    local line = api.nvim_buf_get_lines(buf, er, er + 1, false)[1] or ""
    ec = vim.str_byteindex(
      line,
      "utf-32",
      vim.str_utfindex(line, "utf-32", ec) - 1
    )
  end

  if vim.fn.mode() ~= "n" then
    vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })
  end

  api.nvim_win_set_cursor(win, { sr + 1, sc })
  vim.cmd.normal({ args = { "v" }, bang = true })
  api.nvim_win_set_cursor(win, { er + 1, ec })
end

return M
