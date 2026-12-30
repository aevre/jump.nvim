local check = dofile("tests/check.lua")
local api = vim.api
local jump = require("jump")
local config = require("jump.config")

-- Highlight defaults and colorscheme refresh.
check(config.get("search").highlights.label == "JumpSearchLabel")
local search_label = api.nvim_get_hl(0, { name = "JumpSearchLabel" })
check(
  search_label.bold and search_label.bg and search_label.fg ~= search_label.bg
)
check(
  search_label.bg ~= api.nvim_get_hl(0, { name = "IncSearch", link = false }).bg
)
vim.cmd("colorscheme default")
local restored = api.nvim_get_hl(0, { name = "JumpSearchLabel" })
check(
  restored.bold
    and restored.bg == search_label.bg
    and restored.fg == search_label.fg
)
local function check_backdrop(fg, bg, expected)
  api.nvim_set_hl(0, "Comment", { fg = fg })
  api.nvim_set_hl(0, "Normal", { bg = bg })
  vim.cmd("highlight clear JumpBackdrop")
  api.nvim_exec_autocmds("ColorScheme", {})
  check(api.nvim_get_hl(0, { name = "JumpBackdrop" }).fg == expected)
end
check_backdrop(0x808080, 0x000000, 0x606060)
check_backdrop(0x808080, 0xffffff, 0xa0a0a0)
vim.cmd("colorscheme default")
check(
  config.get("search").backdrop
    and config.get("search").highlights.backdrop == "JumpBackdrop"
)
check(not config.get("search", { backdrop = false }).backdrop)
check(
  config.get("word").backdrop
    and config.get("word").highlights.backdrop == "JumpBackdrop"
)
check(not config.get("word", { backdrop = false }).backdrop)
check(not config.get("line").backdrop)
check(config.get("word").highlights.label == "IncSearch")

-- Setup merging and per-call overrides.
jump.setup({
  highlights = { label = "Title" },
  search = { highlights = { label = "Special" } },
})
check(config.get("search").highlights.label == "Special")
check(config.get("word").highlights.label == "Title")
check(
  config.get("search", { highlights = { label = "Identifier" } }).highlights.label
    == "Identifier"
)
jump.setup()

-- Real input helpers for interactive sessions.
local function buffer(lines)
  api.nvim_buf_set_lines(0, 0, -1, false, lines)
  api.nvim_win_set_cursor(0, { 1, 0 })
end
local function run(mode, keys, opts)
  -- Use real typeahead and getcharstr(), not a stubbed session reader.
  api.nvim_feedkeys(vim.keycode(keys), "nt", false)
  local target = jump[mode](opts)
  check(vim.fn.getcharstr(0) == "", "unconsumed input: " .. mode)
  return target
end

-- Cancellation and Search no-match handling.
buffer({ "hello", "  中文测试" })
check(
  not run("search", "s", { input = { default = "english" } }),
  "Search exits on a first-key miss"
)
check(
  not run("search", "", { query = "missing" }),
  "Search exits on a prefilled miss"
)
check(not run("search", "hello<C-c>"))
check(not run("word", "<Esc>"))
check(not run("line", "<Esc>"))
check(vim.deep_equal(api.nvim_win_get_cursor(0), { 1, 0 }))
check(not jump.cancel(), "cancel left an active session")

-- Failed Search extensions cancel or use the previous query.
buffer({ "origin", "hello" })
check(
  not run("search", "helloX"),
  "Search cancels by default on a failed extension"
)
check(
  vim.deep_equal(api.nvim_win_get_cursor(0), { 1, 0 }),
  "cancel leaves the cursor in place"
)
check(
  run("search", "helloX", { on_no_match = "jump" }).row == 1,
  "per-call policy overrides setup"
)
jump.setup()
local invalid_no_match = { on_no_match = "invalid" } --[[@as any]]
check(
  not pcall(config.get, "search", invalid_no_match),
  "invalid no-match policy is rejected"
)
buffer({ "hello", "hello" })
api.nvim_win_set_cursor(0, { 2, 0 })
local fallback = run(
  "search",
  "helloX",
  { labels = "ab", on_no_match = "jump", jump = { register = true } }
)
check(
  fallback and fallback.row == 1,
  "a failed extension jumps to the previous first-ranked match"
)
check(
  vim.fn.getreg("/") == "\\c\\Vhello",
  "fallback uses the last matching query"
)

-- Search query keys take priority over live labels.
buffer({ "hello", "  中文测试" })
jump.setup({ labels = "lo" })
check(
  run("search", "hellol").row == 0,
  "a matching query extension must take priority over a live label"
)
jump.setup()

-- Visual Search label fallback preserves the query and selection.
buffer({ "origin", "abcdef", "abcdxx" })
local fuzzy_search = {
  labels = "xy",
  input = { default = "xiaohe" },
  matcher = { fuzzy = true, segmented = true },
  jump = { register = true },
}
vim.cmd.normal({ args = { "v" }, bang = true })
local picked = run("search", "ab<Tab><BS>z<Tab>y", fuzzy_search)
check(picked and picked.row == 2, "Tab labels include the second fuzzy target")
check(vim.fn.getreg("/") == "\\c\\Vabz", "Backspace resumes the fuzzy query")
check(vim.fn.mode() == "v" and vim.fn.getpos("v")[2] == 1)
vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })
check(not run("search", "ab<Tab><Esc>", fuzzy_search), "Tab picker cancels")
check(run("search", "ab<CR>", fuzzy_search), "Enter still jumps directly")

-- Char jumps first, then optionally reads a label.
buffer({ "axaxax" })
local char_target = run("char", "x<CR>", { kind = "f", jump_labels = true })
check(char_target and char_target.col == 1, "Char confirms the first hit")

buffer({ "axaxax" })
char_target = run("char", "x", { kind = "f", count = 2, jump_labels = true })
check(char_target and char_target.col == 3, "Char count bypasses labels")

buffer({ "汉x汉x汉" })
api.nvim_win_set_cursor(0, { 1, 8 })
char_target =
  run("char", "xq", { kind = "F", jump_labels = true, labels = "qw" })
check(char_target and char_target.col == 3, "Char labels select another hit")

buffer({ "axaxax" })
char_target = run("char", "xf<Esc>", { kind = "f", jump_labels = true })
check(
  char_target and char_target.col == 3,
  "Char can repeat during label picking"
)
check(not jump.cancel(), "Escape dismisses labels without undoing the jump")

buffer({ "x at origin", "x x" })
check(not run("char", "x", { kind = "f", multi_line = false }))
check(run("char", "x", { kind = "f" }).row == 1)
check(run("char", "", { kind = ";" }).col == 2)
check(run("char", "", { kind = "," }).col == 0)
check(run("char", "", { kind = "," }).row == 0)

buffer({ "x甲x乙" })
api.nvim_win_set_cursor(0, { 1, 4 })
check(run("char", "x", { kind = "T" }).col == 1)

buffer({ "axaxaxay" })
local direct_t = { kind = "t" }
check(run("char", "x", direct_t).col == 0, "t can stay before an adjacent hit")
check(run("char", "", direct_t).col == 2, "repeating t skips the previous hit")
check(run("char", "", direct_t).col == 4, "t can chain")
check(run("char", "", direct_t).col == 0, "t wraps without reversing")
check(
  run("char", "", { kind = "T" }).col == 4,
  "T reverses the active t lookup"
)
check(run("char", "", direct_t).col == 0, "t wraps after reversing")

api.nvim_win_set_cursor(0, { 1, 1 })
check(run("char", "y", direct_t).col == 6, "moving away starts a fresh lookup")

-- A composed Han character can match beyond the visible window.
local lines = { "a中" }
for i = 2, vim.o.lines * 2 do
  lines[i] = "blank"
end
lines[#lines] = "b中"
buffer(lines)
check(run("char", "中", { kind = "f" }).col == 1, "Char accepts Han input")
local next_han = run("char", "", { kind = "f" })
check(
  next_han and next_han.row == #lines - 1 and next_han.col == 1,
  "Char finds Han characters outside the visible window"
)
check(jump.cancel(), "completed Char jump keeps the display active")
check(not jump.cancel(), "Char display cleanup is idempotent")

local function normal_input(keys)
  api.nvim_feedkeys(vim.keycode(keys), "xt", false)
end
vim.keymap.set({ "n", "x" }, "f", function()
  jump.char({ kind = "f" })
end)

-- Drive wraparound through actual Normal-mode mappings.
local function check_char_wrap()
  vim.keymap.set("n", "F", function()
    jump.char({ kind = "F" })
  end)
  buffer({ "axaxax" })

  normal_input("fx")
  check(api.nvim_win_get_cursor(0)[2] == 1, "mapped f finds the first hit")
  normal_input("ff")
  check(api.nvim_win_get_cursor(0)[2] == 5, "mapped f reaches the last hit")
  normal_input("f")
  check(api.nvim_win_get_cursor(0)[2] == 1, "mapped f wraps without reversing")
  normal_input("F")
  check(api.nvim_win_get_cursor(0)[2] == 5, "mapped F reverses and wraps")
  normal_input("f")
  check(api.nvim_win_get_cursor(0)[2] == 1, "mapped f wraps after reversing")

  check(jump.cancel(), "mapped wraparound keeps the Char session visible")
  vim.keymap.del("n", "F")
  jump.setup()
end

check_char_wrap()

vim.keymap.set("n", "T", function()
  jump.char({ kind = "T" })
end)
buffer({ "axxxa" })
api.nvim_win_set_cursor(0, { 1, 4 })

normal_input("Tx")
check(api.nvim_win_get_cursor(0)[2] == 4, "T accepts an adjacent first hit")
vim.keymap.set("n", "t", function()
  jump.char({ kind = "t" })
end)
normal_input("t")
check(
  api.nvim_win_get_cursor(0)[2] == 3,
  "T repeat visits the middle adjacent hit"
)
normal_input("t")
check(
  api.nvim_win_get_cursor(0)[2] == 2,
  "T repeat reaches the last adjacent hit"
)
vim.keymap.del("n", "t")
vim.keymap.del("n", "T")

buffer({ "axaxax" })
normal_input("2fx")
check(api.nvim_win_get_cursor(0)[2] == 3, "mapped count must bypass labels")
normal_input("0dfx")
check(
  api.nvim_get_current_line() == "axax",
  "native operator-pending f must remain intact"
)
normal_input(".")
check(
  api.nvim_get_current_line() == "ax",
  "native dot repeat must remain intact"
)
buffer({ "origin", "xx" })
normal_input("v1fx")
check(
  vim.fn.mode() == "v" and vim.fn.getpos("v")[2] == 1,
  "Char must preserve the Visual anchor"
)
check(
  api.nvim_win_get_cursor(0)[1] == 2,
  "Visual Char must move the active endpoint"
)
normal_input("<Esc>")
vim.keymap.del({ "n", "x" }, "f")

-- Tree-sitter selection and interactive picker lifecycle.
buffer({ "local value = foo(123)" })
vim.bo.filetype = "jump_test_missing_parser"
check(not jump.treesitter(), "no parser must not enter Visual mode")
check(
  not jump.treesitter_pick(),
  "picker must not wait for input without a parser"
)
check(
  not jump.treesitter_search(),
  "syntax search must not wait without a parser"
)
check(vim.fn.mode() == "n")
vim.bo.filetype = "lua"
local parser_ok, parser = pcall(vim.treesitter.get_parser, 0)
if parser_ok and parser then
  buffer({ 'local s = "中文中文"' })
  local ts = require("jump.modes.treesitter")
  local nodes = ts.search_targets(parser, {
    {
      win = api.nvim_get_current_win(),
      buf = api.nvim_get_current_buf(),
      row = 0,
      col = 11,
      type = "search",
      match = {
        col = 11,
        end_col = 17,
        kind = "exact",
        score = 0,
        scheme = "literal",
      },
    },
    {
      win = api.nvim_get_current_win(),
      buf = api.nvim_get_current_buf(),
      row = 0,
      col = 17,
      type = "search",
      match = {
        col = 17,
        end_col = 23,
        kind = "exact",
        score = 0,
        scheme = "literal",
      },
    },
  })
  check(#nodes == 1, "two matches in one node share one label")

  check(
    run(
      "treesitter_search",
      "zhongwen<Tab>a",
      { input = { default = "pinyin" } }
    ),
    "pinyin selects a syntax node"
  )
  local text = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
  check(text[1] == "中文中文", "the full named node is selected")
  local anchor, cursor = vim.fn.getpos("v"), api.nvim_win_get_cursor(0)

  check(
    not run(
      "treesitter_search",
      "中文<Tab><Esc>",
      { input = { default = "english" } }
    )
  )
  check(
    vim.fn.mode() == "v"
      and vim.deep_equal(anchor, vim.fn.getpos("v"))
      and vim.deep_equal(cursor, api.nvim_win_get_cursor(0)),
    "cancel preserves the Visual selection"
  )
  normal_input("<Esc>")

  buffer({ "local value = foo(123)" })
  check(
    run(
      "treesitter_search",
      "<CR>",
      { query = "foo(123)", input = { default = "english" } }
    )
  )
  text = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
  check(
    text[1] == "foo(123)",
    "Enter selects the node covering the entire match"
  )
  normal_input("<Esc>")

  api.nvim_win_set_cursor(0, { 1, 18 })
  check(jump.treesitter())
  local first = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
  check(vim.fn.mode() == "v" and first[1] == "123")
  check(jump.treesitter())
  local parent = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
  check(
    #parent[1] > #first[1],
    "Tree-sitter should expand the Visual selection"
  )
  normal_input("<Esc>")

  buffer({ "local value = foo(", '  "中文"', ")" })
  local function pick(keys)
    api.nvim_win_set_cursor(0, { 2, 4 })
    api.nvim_feedkeys(vim.keycode(keys), "nt", false)
    return jump.treesitter_pick()
  end
  check(
    not pick(";;<Esc>")
      and vim.fn.mode() == "n"
      and vim.deep_equal(api.nvim_win_get_cursor(0), { 2, 4 }),
    "cancel must not select a node"
  )
  check(pick("<CR>"), "Enter selects the innermost node")
  local inner = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
  check(
    vim.deep_equal(inner, { "中文" }),
    "includes the final multibyte character"
  )
  normal_input("<Esc>")
  check(pick("d"), "label selects an ancestor")
  local ancestor = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."))
  check(
    vim.deep_equal(ancestor, { "(", '  "中文"', ")" }),
    "multiline arguments range"
  )
  normal_input("<Esc>")
  check(pick(";;<CR>"), "semicolon expands the selection before confirmation")
  check(
    vim.deep_equal(
      vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos(".")),
      ancestor
    )
  )
  normal_input("<Esc>")
  check(pick(";,<CR>"), "comma shrinks the selection before confirmation")
  check(
    vim.deep_equal(
      vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos(".")),
      inner
    )
  )
  normal_input("<Esc>")
  check(pick("d"))
  api.nvim_feedkeys(vim.keycode(";<Esc>"), "nt", false)
  check(not jump.treesitter_pick() and vim.fn.mode() == "v")
  check(
    vim.deep_equal(
      vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos(".")),
      ancestor
    ),
    "cancel preserves Visual selection"
  )
  normal_input("<Esc>")

  local selection = vim.o.selection
  vim.o.selection = "exclusive"
  check(pick("<CR>"))
  check(
    vim.deep_equal(
      vim.fn.getregion(
        vim.fn.getpos("v"),
        vim.fn.getpos("."),
        { exclusive = true }
      ),
      { "中文" }
    )
  )
  normal_input("<Esc>")
  vim.o.selection = selection
end
vim.bo.filetype = ""

-- Search label, Unicode, and line/window behavior.
buffer({ "hello", "  中文测试" })
local target = run("search", "中文<BS>文a")
check(
  target and target.row == 1 and target.col == 2,
  "live Search label or Unicode backspace failed"
)

buffer({ "hell", "hello" })
check(
  run("search", "hellx", { labels = "ox" }).label == "x",
  "query continuation key must not be displayed as a label"
)

buffer({ "hello hell" })
api.nvim_win_set_cursor(0, { 1, 5 })
check(
  run("search", "o", { query = "hell", direction = "forward", labels = "ox" }).col
    == 6,
  "an out-of-direction query extension must not reserve a label"
)

buffer({ "q q q q" })
check(
  run("search", "qb", { labels = "ab" }).col == 2,
  "Search uses single-key labels"
)
api.nvim_win_set_cursor(0, { 1, 0 })
check(
  run("search", "q<CR>").col == 0,
  "Enter jumps to the first match instead of entering label mode"
)

buffer({ "ho", "he" })
check(
  run("search", "heb", { labels = "ab" }).row == 1,
  "remaining match should retain its label"
)

-- Word boundaries and target positions.
buffer({ "api中文!" })
check(run("word", "s").col == 3, "ASCII/Han word boundary")
api.nvim_win_set_cursor(0, { 1, 0 })
check(run("word", "s", { position = "end" }).col == 6, "Han word end")

-- Buffer-local iskeyword and configured empty pairs.
buffer({ "foo_bar () {} [] baz" })
local old_iskeyword = vim.bo.iskeyword
vim.bo.iskeyword = old_iskeyword:gsub(",_", "")
local targets = require("jump.modes.targets")
local keyword_targets =
  targets("word", config.get("word", { position = "end" }), "")
check(keyword_targets[1].col == 2, "iskeyword splits underscore words")
local pair_targets = targets(
  "word",
  config.get("word", { pairs = { "()", "{}", "[]", '""' } }),
  ""
)
local found_pair = false
for _, pair_target in ipairs(pair_targets) do
  found_pair = found_pair or pair_target.col == 11
end
check(found_pair, "empty pairs are words")
vim.bo.iskeyword = old_iskeyword

-- Word filtering and label selection.
buffer({ "api中文!" })
api.nvim_win_set_cursor(0, { 1, 0 })
check(
  run("word", "<CR>a", { query = "zhongwen" }).col == 3,
  "pinyin Word filter"
)

buffer({ "a b c d" })
check(
  run("word", "ab", { labels = "ab" }).col == 6,
  "multi-key label was shadowed"
)

-- Line target position.
buffer({ "abc" })
local line_targets = require("jump.modes.targets")
local line_end =
  line_targets("line", config.get("line", { position = "end" }), "")
check(line_end[1].col == 2, "Line end position")

-- Prompt rendering and line label rendering.
buffer({ "alpha", "  中文" })
local ui = require("jump.ui")
local echo, calls = api.nvim_echo, 0
api.nvim_echo = function()
  calls = calls + 1
end
ui.show({}, "", "Search", config.get("search"))
ui.clear()
check(calls == 0, "default sessions must not emit prompt messages")
local with_prompt = config.get("search", { prompt = true })
ui.show({}, "", "Search  hello", with_prompt)
ui.show({}, "", "Search  hello", with_prompt)
check(calls == 1, "identical prompt updates should not emit another message")
ui.clear()
check(calls == 2, "clear should only reset a displayed prompt")
api.nvim_echo = echo
local win, buf = api.nvim_get_current_win(), api.nvim_get_current_buf()
local invalid_label_style = { label_style = "eol" } --[[@as any]]
local ok, err = pcall(config.get, "search", invalid_label_style)
check(not ok and tostring(err):find("invalid label_style", 1, true))
local mark = api.nvim_buf_set_extmark
local style, column
local backdrop_marks
api.nvim_buf_set_extmark = function(buffer_id, ns, row, col, opts)
  if backdrop_marks and opts.hl_group == "JumpBackdrop" then
    backdrop_marks[row] = { col, opts.end_row, opts.end_col }
  end
  if opts.virt_text then
    style, column = opts.virt_text_pos, col
  end
  return mark(buffer_id, ns, row, col, opts)
end
---@param mode Jump.Mode
---@param options Jump.Options
---@param expected 'overlay'|'inline'
local function check_label_style(mode, options, expected)
  ---@type Jump.Target
  local check_target = {
    win = win,
    buf = buf,
    row = 0,
    col = 0,
    type = mode,
    label = "a",
  }
  if mode == "search" then
    check_target.match =
      { col = 0, end_col = 2, kind = "exact", score = 0, scheme = "literal" }
  end
  style, column = nil, nil
  ui.show({ check_target }, "", mode, config.get(mode, options))
  ui.clear()
  check(
    style == expected and column == (mode == "search" and 2 or 0),
    "unexpected label rendering: " .. mode
  )
end
-- Search and Word label styles.
check_label_style("search", {}, "overlay")
check_label_style("search", { label_style = "inline" }, "inline")
check_label_style("word", { label_style = "inline" }, "overlay")
local function check_line_label(position, expected_style, message)
  style, column = nil, nil
  ui.show(
    { { win = win, buf = buf, row = 0, col = 0, type = "line", label = "a" } },
    "",
    "Line",
    config.get("line", { label_position = position })
  )
  ui.clear()
  check(style == expected_style and column == 0, message)
end

check_line_label(
  "right",
  "right_align",
  "right Line labels use the window edge"
)
check_line_label("left", "overlay", "left Line labels use the line start")

-- The directional backdrop is drawn before any character has been entered.
buffer({ "above", "a汉b", "below" })
api.nvim_win_set_cursor(0, { 2, 1 })
backdrop_marks = {}
check(not run("char", "<Esc>", { kind = "f", backdrop = true }))
check(vim.deep_equal(backdrop_marks, { [1] = { 4, 2, 0 }, [2] = { 0, 3, 0 } }))
backdrop_marks = {}
check(not run("char", "<Esc>", { kind = "F", backdrop = true }))
check(vim.deep_equal(backdrop_marks, { [0] = { 0, 1, 0 }, [1] = { 0, 1, 1 } }))
backdrop_marks = {}
check(
  not run("char", "<Esc>", { kind = "f", multi_line = false, backdrop = true })
)
check(vim.deep_equal(backdrop_marks, { [1] = { 4, 2, 0 } }))
backdrop_marks = {}
vim.cmd.redraw({ bang = true })
check(next(backdrop_marks) == nil, "cancel must clear the Char backdrop")
backdrop_marks = nil
api.nvim_buf_set_extmark = mark

-- Gutter labels preserve the user's statuscolumn.
buffer({ "alpha", "  中文" })
vim.wo.statuscolumn = "%l|"
ui.show(
  { { win = win, buf = buf, row = 1, col = 2, type = "line", label = "ab" } },
  "a",
  "Line",
  config.get("line")
)
check(
  api
    .nvim_eval_statusline(vim.wo.statuscolumn, { winid = win, use_statuscol_lnum = 2 }).str
    :match("^%s*b%s*$")
)
ui.clear()
check(
  vim.wo.statuscolumn == "%l|",
  "clear must restore the original statuscolumn"
)
check(not run("line", "<Esc>"))
check(
  vim.wo.statuscolumn == "%l|",
  "Line cancellation must restore statuscolumn"
)
check(
  run("line", "<CR>a", { query = "zhongwen" }).col == 2,
  "Line filter target"
)
check(vim.wo.statuscolumn == "%l|", "Line selection must restore statuscolumn")
buffer({ "origin" })
vim.cmd("vnew")
buffer({ "destination" })
local destination = api.nvim_get_current_win()
vim.wo.statuscolumn = "%l:"
api.nvim_set_current_win(win)
check(not run("search", "d", { scope = "window" }))
check(
  api.nvim_get_current_win() == win,
  "single-window override must stay in the origin"
)
check(
  run("search", "desa").win == destination,
  "Search visits splits by default"
)
for _, mode in ipairs({ "word", "line" }) do
  api.nvim_set_current_win(win)
  check(run(mode, "a").win == win, mode .. " defaults to the current window")
  check(
    run(mode, "s", { scope = "windows" }).win == destination,
    mode .. " can jump to another split"
  )
end
check(
  vim.wo[win].statuscolumn == "%l|"
    and vim.wo[destination].statuscolumn == "%l:"
)
local collect = require("jump.core.collect")
local function windows(opts)
  return vim.tbl_map(function(view)
    return view.win
  end, collect.views(config.get("search", opts)))
end
vim.bo.filetype = "noice"
api.nvim_set_current_win(win)
check(vim.deep_equal(windows(), { win }), "default exclusion matches filetype")
check(
  vim.tbl_contains(windows({ exclude = {} }), destination),
  "an empty list overrides defaults"
)
check(vim.deep_equal(
  windows({
    exclude = {
      function(w)
        return w == destination
      end,
    },
  }),
  { win }
))
api.nvim_set_current_win(destination)
check(
  vim.deep_equal(windows(), { win }),
  "multi-window exclusion also applies to the origin"
)
check(
  vim.deep_equal(windows({ scope = "window" }), { destination }),
  "single-window mode ignores excludes"
)
local invalid_exclude = { exclude = { true } } --[[@as any]]
check(
  not pcall(config.get, "search", invalid_exclude),
  "invalid exclusion entries are rejected"
)
vim.cmd("close!")
buffer({ "origin", "  中文字", "end" })
local function search_motion(jump_opts, query, keys)
  return run(
    "search",
    keys or "",
    { query = query or "中文", jump = jump_opts }
  )
end
check(search_motion({ autojump = true, pos = "end" }))
check(
  vim.deep_equal(api.nvim_win_get_cursor(0), { 2, 5 }),
  "jump to last Han character"
)
api.nvim_win_set_cursor(0, { 1, 0 })
check(search_motion({ autojump = true, pos = "end", offset = 1 }))
check(
  vim.deep_equal(api.nvim_win_get_cursor(0), { 2, 8 }),
  "offset counts characters"
)
check(search_motion({ autojump = true, pos = "range", inclusive = false }))
check(vim.fn.mode() == "v" and vim.o.selection == "exclusive")
vim.cmd("normal! y")
check(
  vim.fn.getreg('"') == "中文" and vim.o.selection ~= "exclusive",
  "range and selection restoration"
)
vim.cmd("clearjumps")
api.nvim_win_set_cursor(0, { 1, 0 })
check(search_motion({ autojump = true, jumplist = false }))
check(#vim.fn.getjumplist()[1] == 0, "disabled jumplist")
api.nvim_win_set_cursor(0, { 1, 0 })
vim.o.hlsearch = true
vim.v.hlsearch = 1
check(search_motion({
  autojump = true,
  register = true,
  history = true,
  nohlsearch = true,
}))
check(#vim.fn.getjumplist()[1] > 0, "jumplist enabled")
check(
  vim.fn.getreg("/") == "\\c\\V中文"
    and vim.fn.histget("search", -1) == vim.fn.getreg("/")
)
check(vim.v.hlsearch == 0, "native search highlight cleared")
buffer({ "q q" })
check(
  not run(
    "search",
    "<Esc>",
    { query = "q", max_targets = 1, jump = { autojump = true } }
  ),
  "limit must not create a false unique match"
)
print("jump.nvim session tests: ok")
