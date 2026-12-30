local api = vim.api
local M = {}
local ns = api.nvim_create_namespace("jump.nvim")
-- Draw above syntax, semantic tokens and diagnostics, while keeping matches above the backdrop.
local priority = vim.hl.priorities.user + 1

local function set_highlights()
  local normal = api.nvim_get_hl(0, { name = "Normal", link = false })
  local comment = api.nvim_get_hl(0, { name = "Comment", link = false })
  local light = vim.o.background == "light"
  local bg = normal.bg or (light and 0xffffff or 0x000000)
  local fg = comment.fg or normal.fg or (light and 0x303030 or 0xd0d0d0)
  local dim = 0

  for _, shift in ipairs({ 16, 8, 0 }) do
    local unit = 2 ^ shift
    local from, to = math.floor(fg / unit) % 256, math.floor(bg / unit) % 256
    dim = dim + math.floor(to + (from - to) * 0.75 + 0.5) * unit
  end

  api.nvim_set_hl(
    0,
    "JumpBackdrop",
    { default = true, fg = dim, ctermfg = light and 244 or 240 }
  )

  api.nvim_set_hl(0, "JumpSearchLabel", {
    default = true,
    fg = "#18181c",
    bg = "#f089df",
    ctermfg = 17,
    ctermbg = 153,
    bold = true,
  })
end

set_highlights()

api.nvim_create_autocmd("ColorScheme", {
  group = api.nvim_create_augroup("jump.nvim.highlights", { clear = true }),
  callback = set_highlights,
})

local column_format = "%!v:lua.require'jump.ui'.statuscolumn()"
local saved_columns = {} ---@type table<integer, string>
local line_labels = {} ---@type table<integer, table<integer, Jump.Target>>
local last_prompt ---@type string?

---@class Jump.Frame
---@field windows table<integer, Jump.Target[]>
---@field backdrop table<integer, Jump.View>
---@field prefix string
---@field preview? Jump.Target
---@field opts Jump.ResolvedConfig
local frame ---@type Jump.Frame?

---@param current Jump.Frame
local function draw_backdrop(current, win, buf, top, bottom)
  local view = current.backdrop[win]

  if not view or view.buf ~= buf then
    return
  end

  for row = math.max(top, view.first), math.min(bottom, view.last - 1) do
    local first_col = row == view.row and view.first_col or 0
    local last_col = row == view.row and view.last_col or nil

    if not view.skip[row] and (not last_col or first_col < last_col) then
      api.nvim_buf_set_extmark(buf, ns, row, first_col, {
        ephemeral = true,
        end_row = last_col and row or row + 1,
        end_col = last_col or 0,
        hl_group = current.opts.highlights.backdrop,
        hl_eol = last_col == nil,
        priority = priority,
        strict = false,
      })
    end
  end
end

---@param current Jump.Frame
---@param target Jump.Target
---@param range [integer, integer, integer, integer]
local function draw_node_labels(current, target, range, top, bottom)
  if not target.label then
    return
  end

  local sr, sc, er, ec = unpack(range)

  if ec == 0 then
    er = er - 1
    ec = #(api.nvim_buf_get_lines(target.buf, er, er + 1, false)[1] or "")
  end

  local opts = {
    ephemeral = true,
    virt_text = {
      {
        target.label:sub(#current.prefix + 1),
        current.opts.highlights.label,
      },
    },

    virt_text_pos = "overlay",
    priority = 1001,
  }

  if sr >= top and sr <= bottom then
    api.nvim_buf_set_extmark(target.buf, ns, sr, sc, opts)
  end

  if er >= top and er <= bottom and (sr ~= er or sc ~= ec) then
    api.nvim_buf_set_extmark(target.buf, ns, er, ec, opts)
  end
end

---@param current Jump.Frame
---@param target Jump.Target
local function draw_target(current, target)
  local groups = current.opts.highlights
  local match = target.match
  local preview = target == current.preview

  if match then
    api.nvim_buf_set_extmark(target.buf, ns, target.row, match.col, {
      ephemeral = true,
      end_col = match.end_col,
      hl_group = (target.type == "search" and preview and groups.preview)
        or (target.type == "char" and preview and groups.selected)
        or groups.match,
      priority = priority + 1,
    })
  end

  local label = target.label
  if not label then
    return
  end

  if target.type == "line" then
    if current.opts.label_position == "gutter" then
      return
    end

    api.nvim_buf_set_extmark(target.buf, ns, target.row, 0, {
      ephemeral = true,
      virt_text = {
        { label:sub(#current.prefix + 1), groups.label },
      },
      virt_text_pos = current.opts.label_position == "right" and "right_align"
        or "overlay",
      priority = priority + 2,
    })
    return
  end

  local search_match = target.type == "search" and match or nil
  local col = search_match and search_match.end_col or target.col
  local group = not search_match
      and preview
      and (target.type == "char" and groups.selected or groups.preview)
    or groups.label

  api.nvim_buf_set_extmark(target.buf, ns, target.row, col, {
    ephemeral = true,
    virt_text = {
      {
        label:sub(#current.prefix + 1),
        group,
      },
    },
    virt_text_pos = (target.type == "search" and current.opts.label_style)
      or "overlay",
    priority = priority + 2,
  })
end

api.nvim_set_decoration_provider(ns, {
  on_win = function(_, win, buf, top, bottom)
    local current = frame
    if not current then
      return false
    end

    draw_backdrop(current, win, buf, top, bottom)
    for _, target in ipairs(current.windows[win] or {}) do
      if target.buf == buf then
        if target.node_range then
          draw_node_labels(current, target, target.node_range, top, bottom)
        elseif target.row >= top and target.row <= bottom then
          draw_target(current, target)
        end
      end
    end
    return false
  end,
})

function M.statuscolumn()
  local win = tonumber(vim.g.statusline_winid)
  local rows = line_labels[win]
  local target = rows and rows[vim.v.lnum]

  if
    frame
    and win
    and vim.v.virtnum == 0
    and target
    and api.nvim_win_get_buf(win) == target.buf
  then
    local group = target == frame.preview and frame.opts.highlights.preview
      or frame.opts.highlights.label
    local suffix = (target.label or ""):sub(#frame.prefix + 1)

    return "%C%s%=%#" .. group .. "#" .. suffix .. "%* "
  end

  return "%C%s%=%l"
end

---@param targets Jump.Target[]
---@param prefix string
---@param status string
---@param opts Jump.ResolvedConfig
---@param backdrop? Jump.View[]
function M.show(targets, prefix, status, opts, backdrop)
  frame = { windows = {}, backdrop = {}, prefix = prefix, opts = opts }
  line_labels = {}

  for _, view in ipairs(backdrop or {}) do
    frame.backdrop[view.win] = view
  end

  for _, target in ipairs(targets) do
    if (target.label or ""):sub(1, #prefix) == prefix then
      frame.preview = opts.preview and (frame.preview or target) or nil
      local items = frame.windows[target.win] or {}
      items[#items + 1] = target
      frame.windows[target.win] = items

      if target.type == "line" and opts.label_position ~= "right" then
        local rows = line_labels[target.win] or {}
        rows[target.row + 1] = target
        line_labels[target.win] = rows
      end
    end
  end

  for win in pairs(line_labels) do
    if saved_columns[win] == nil and api.nvim_win_is_valid(win) then
      saved_columns[win] = vim.wo[win].statuscolumn
      vim.wo[win].statuscolumn = column_format
    end
  end

  vim.cmd("redraw!")

  if opts.prompt and status ~= last_prompt then
    api.nvim_echo({ { status, "ModeMsg" } }, false, { id = "jump.nvim.prompt" })
    last_prompt = status
  end
end

function M.clear()
  frame = nil
  line_labels = {}

  for win, previous in pairs(saved_columns) do
    if
      api.nvim_win_is_valid(win) and vim.wo[win].statuscolumn == column_format
    then
      vim.wo[win].statuscolumn = previous
    end
  end

  saved_columns = {}

  if last_prompt then
    last_prompt = nil
    api.nvim_echo({}, false, { id = "jump.nvim.prompt" })
  end

  vim.cmd("redraw!")
end

return M
