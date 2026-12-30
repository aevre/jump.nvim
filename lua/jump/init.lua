local config = require("jump.config")
local session = require("jump.modes.session")
local input = require("jump.input")
local M = {}

---@param opts? Jump.Config
function M.setup(opts)
  config.setup(opts)
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("jump.nvim", { clear = true }),
    callback = session.cancel,
  })
end

---@param opts? Jump.Options
---@return Jump.Target?, string?
function M.search(opts)
  return session.run("search", config.get("search", opts))
end

---@param opts? Jump.WordOptions
---@return Jump.Target?, string?
function M.word(opts)
  return session.run("word", config.get("word", opts))
end

---@param opts? Jump.LineOptions
---@return Jump.Target?, string?
function M.line(opts)
  return session.run("line", config.get("line", opts))
end

---@param opts Jump.JumpOptions
---@return Jump.Target?, string?
function M.jump(opts)
  local mode = opts and opts.mode

  if mode ~= "search" and mode ~= "word" and mode ~= "line" then
    error("jump.nvim: mode must be search, word, or line", 2)
  end

  return M[mode](opts)
end

---@param opts Jump.CharOptions
---@return Jump.Target?, string?
function M.char(opts)
  local kind = opts and opts.kind

  if
    not kind or not vim.tbl_contains({ "f", "F", "t", "T", ";", "," }, kind)
  then
    error("jump.nvim: char kind must be f, F, t, T, ;, or ,", 2)
  end

  return session.char(kind, config.get("char", opts))
end

---Select the enclosing Tree-sitter node, or expand the active Visual selection.
---@return boolean, string?
function M.treesitter()
  local mode = vim.fn.mode(true)
  if mode ~= "n" and mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    return false,
      "jump.nvim: Tree-sitter selection requires Normal or Visual mode"
  end
  local ok, parser = pcall(vim.treesitter.get_parser, 0)
  if not ok or not parser then
    return false, "jump.nvim: no Tree-sitter parser for current buffer"
  end
  local selected, err = pcall(vim.treesitter.select, "parent", vim.v.count1)
  if not selected then
    return false, tostring(err)
  end
  return true
end

---Pick a named Tree-sitter node or one of its ancestors by label.
---@param opts? Jump.Options
---@return boolean, string?
function M.treesitter_pick(opts)
  return session.treesitter(config.get("treesitter", opts))
end

---Search visible text and select the smallest named node containing a match.
---@param opts? Jump.Options Search options; scope is always the current window.
---@return Jump.Target?, string?
function M.treesitter_search(opts)
  return session.treesitter_search(
    config.get(
      "search",
      vim.tbl_extend("force", opts or {}, { scope = "window" })
    )
  )
end

function M.cancel()
  return session.cancel()
end

---@param name string
---@param provider Jump.InputProvider
function M.register_input(name, provider)
  return input.register(name, provider)
end

---@param name string
---@param scheme Jump.DoublePinyinScheme
function M.register_double_pinyin(name, scheme)
  input.register(
    name,
    require("jump.input.double_pinyin").provider(
      scheme,
      input.get("pinyin").codes
    )
  )
end

return M
