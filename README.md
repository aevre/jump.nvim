# jump.nvim

[简体中文](README.zh-CN.md)

A Neovim **0.13+** jump plugin with three distinct workflows: Flash-style Search, Hop-style Word and Line, and literal, Mandarin full-pinyin, and Xiaohe double-pinyin matching. Flash and Hop are not runtime dependencies.

## Install

Keep the entire `jump.nvim` directory, including `data/`, and add its root to `runtimepath`. Replace `/path/to/jump.nvim` with the path to your local checkout. For example, in `init.lua`:

```lua
vim.opt.runtimepath:prepend('/path/to/jump.nvim')
local jump = require('jump')
jump.setup({})

vim.keymap.set('n', '<leader>js', function() jump.search() end, { desc = 'Jump: search' })
vim.keymap.set('n', '<leader>jw', function() jump.word() end, { desc = 'Jump: word' })
vim.keymap.set('n', '<leader>jl', function() jump.line() end, { desc = 'Jump: line' })
```

## Usage

| Mode | Workflow | Label points to |
| --- | --- | --- |
| Search | Type a query, then type a displayed label to jump without pressing Enter. Keys that can continue the query are not shown as labels. | The start of a match. |
| Word | Type a displayed label immediately, or enter filter mode with `filter = true` or a prefilled `query`. | An ASCII word or a Han text segment. |
| Line | Type a displayed label immediately, or enter filter mode with `filter = true` or a prefilled `query`. | A configured column on a line, not the location of the filter match. |

In Search, `<CR>` optionally jumps to the first ranked match; it does not enter label selection. Search uses single-key labels and preserves existing assignments when possible as the query narrows. Word and Line start in filter entry when `filter = true` is set; press `<CR>` to accept the filter and select a label. Pass `query` to prefill that filter. `<Esc>` cancels rather than jumping. The preview highlight marks the first currently selectable target; it does not move the cursor.

Word treats consecutive ASCII letters, digits, and underscores as one word, and consecutive Han characters as one segment. Whitespace, punctuation, and boundaries between ASCII words and Han split runs. This is intentionally character-run segmentation, not linguistic word segmentation; use a narrower `range` or a custom collector if dictionary word boundaries are required.

### Query examples

| `input.default` | Type | Finds |
| --- | --- | --- |
| `english` | `config` | Literal `config` (case-insensitive by default). |
| `pinyin` (default) | `zhongwen`, `nihao`, `shurufa` | `中文`, `你好`, `输入法`. |
| `pinyin` | `api中文` or `apizhongwen` | Mixed text such as `API中文`. |
| `pinyin` | `chongqing` | `重庆`, using an alternate reading of `重`. |
| `xiaohe` | `vswf`, `nihk`, `isqk` | `中文`, `你好`, `重庆` in Xiaohe. |

Pinyin and Xiaohe also accept literal text. Type romanization without tone marks or numbers; use `v` for `ü` in full pinyin. With partial matching enabled, `zhongw` can match `中文`, or `vsw` in Xiaohe. The dictionary supplies per-character readings, not context-sensitive pronunciation.

```lua
local jump = require('jump')
jump.search({ input = { default = 'xiaohe' }, query = 'vswf' })
-- Alternatively, from another mapping or command:
-- jump.word({ filter = true, query = 'zhongwen' })
-- jump.line({ filter = true, input = { default = 'xiaohe' }, query = 'vswf' })
```

### Custom double-pinyin schemes

Xiaohe is a bundled, optional scheme that loads on first use. `double_pinyin` remains an alias for `xiaohe`; no extra plugin is required. To register a different layout, use the same mapping interface:

```lua
local jump = require('jump')
jump.register_double_pinyin('my_shuangpin', {
  initial = { zh = 'a' },
  final = { ong = 'b', en = 'c' },
  zero = { ai = 'dd' },
})
jump.setup({ input = { default = 'my_shuangpin' } })
```

This deliberately incomplete example matches `中文` with `abwc` and `爱` with `dd`. Fill in your layout's complete maps for everyday use. `initial` and `final` map to one lowercase ASCII letter or `;`; `zero` maps an entire zero-initial syllable to two keys. Unlisted one-letter initials keep their own key; any syllable without a complete mapping is skipped. Use `v` for `ü`. All schemes retain literal matching and reuse the multi-reading dictionary. For rules beyond the maps, use `register_input()`.

## Configuration

Options merge in this order: built-in defaults → top-level `setup()` options → the `search`, `word`, or `line` section → per-call options.

```lua
require('jump').setup({
  input = { default = 'pinyin', case_sensitive = false },
  scope = 'window',
  direction = 'both',
  matcher = { max_gap = 0, fuzzy = false, partial = true, segmented = false },
  max_targets = 300,
  max_line_bytes = 2048,
  max_query_bytes = 64,
  search = { scope = 'windows', preview = true },
  word = { word_position = 'start' },
  line = { position = 'nonblank', include_empty = false },
  highlights = {
    match = 'Search',
    label = 'IncSearch',
    preview = 'Visual',
    selected = 'IncSearch',
  },
})
```

- **Scope:** Search defaults to normal splits in the current tab. Word and Line default to the current window; set `scope = 'windows'` to jump across splits. `window` scans visible rows in the current window; `windows` scans visible rows in windows in the current tab. `range = { first, last }` intersects that scope with inclusive, 1-based buffer rows. `forward` and `backward` are relative to each window’s cursor.
- **Window exclusions:** In `scope = 'windows'`, `exclude` accepts exact filetype strings and `function(win)` predicates. A true result skips the window, including the starting window. The default list is `notify`, `cmp_menu`, `noice`, and `flash_prompt`. A custom list replaces it; `{}` clears it. Other windows still need to be focusable, non-floating splits with normal buffers. Single-window scope ignores the list.
- **Matches:** Contiguous exact, prefix, and substring matches are enabled by default. `matcher.max_gap` allows skipped text characters; `fuzzy = true` allows a literal substitution. `segmented = true` treats apostrophes as encoding boundaries, e.g. `xi'an`. Use `matcher.rank` to assign scores to `exact`, `prefix`, `substring`, `noncontiguous`, and `fuzzy`; lower scores win, and `false` disables a kind.
- **Labels:** Set `labels` to unique ASCII letters or digits, easiest first. `max_targets` bounds the candidate list. The byte limits bound the query and text processed by the matcher.
- **Word positions:** `word_position` is `start` or `end`; `end` lands on the last character, not after it.
- **Line positions:** Set `position` to `first`, `nonblank`, `middle`, or a 1-based character column. Use `include_empty` for whitespace-only lines and `include_current` to control the starting window’s cursor line. A Line filter tests the whole line and still produces at most one target per line per window.
- **Search label style:** `search = { label_style = 'inline' }` inserts labels after the match without covering the following text, but shifts the displayed text to the right. The default is `'overlay'`. Word and Line are unchanged.
- **Prompt:** Per-keystroke messages are off by default so notification plugins do not repeatedly pop them up. Set `prompt = true` (for example, `search = { prompt = true }`) to show the live query or label prefix in the message area.
- **Display:** Search and Word dim text in scope with `JumpBackdrop` by default (the theme's `Comment` foreground blended 25% toward the background) while keeping labels and matches visible. Override the group with `highlights.backdrop`. Disable it with `search.backdrop = false` or `word.backdrop = false`. Search overlays labels after the match using `JumpSearchLabel` (bold navy text on a soft blue background by default) and highlights the previewed match with `IncSearch`. Word labels mark jump destinations. Line labels appear in the number gutter, without covering the text, even when line numbers are off. Line temporarily replaces the window's `statuscolumn` and restores it afterwards. `highlights` maps `match`, `label`, `preview`, and `selected` to Neovim highlight groups; define custom groups with `vim.api.nvim_set_hl()`. Set `preview = false` to hide the active-candidate highlight.

## Optional Char and Tree-sitter mappings

No keys are mapped by default. To opt in:

```lua
local jump = require('jump')
for _, key in ipairs({ 'f', 'F', 't', 'T', ';', ',' }) do
  vim.keymap.set({ 'n', 'x' }, key, function() jump.char({ kind = key }) end)
end
vim.keymap.set({ 'n', 'x' }, 'S', jump.treesitter)
```

`char({ kind = ... })` reads one literal, case-sensitive character. Pick a label or press `<CR>` for the nearest target. An explicit count selects the Nth target without labels. Char stays in the current window and searches visible, unfolded lines by default; set `char = { multi_line = false }` in `setup()` for current-line only. `;` and `,` repeat the last successful Char lookup in the original or opposite direction, without labels.

`treesitter()` selects the node at the cursor or expands the existing Visual selection. It uses Neovim's selector and requires a parser for the current buffer; it does not install one. Neither API is an operator-pending motion. Keep the mappings in `n`/`x` so native `df`, `ct`, and `.` remain unchanged.

## Lua API

| Call | Contract |
| --- | --- |
| `jump.setup(opts?)` | Configure defaults and per-mode overrides. |
| `jump.search(opts?)`, `jump.word(opts?)`, `jump.line(opts?)` | Run the selected workflow and return a `Jump.Target` on success, or `nil` with a reason on cancellation or if another session is active. Errors raise. |
| `jump.cancel()` | Request cancellation of the active session. |
| `jump.register_double_pinyin(name, scheme)` | Register a layout by its initial, final, and zero-initial maps. |
| `jump.register_input(name, provider)` | Register a uniquely named scheme selectable via `input.default`. |

A target contains `buf`, `win`, `row`, `col`, and `type`, and may include `label` and `match`. `row` and `col` are zero-based buffer coordinates, with `col` measured in UTF-8 **bytes**. A `Jump.MatchResult` has a zero-based, end-exclusive byte range (`col`, `end_col`), plus `kind`, `score`, and `scheme`.

A custom provider implements `codes(char, codepoint)`, returning UTF-8 encodings for one character, or `{}` to leave only its always-available literal form. It may implement `query(query)` to normalize query text. Override the matcher with `match(text, query, opts)`, returning `Jump.MatchResult[]` relative to the supplied text. See [LuaLS types](lua/jump/types.lua) for the complete contracts.

See `:help jump.nvim` for in-editor documentation, or `:help jump.nvim-zh` for Chinese. If the tags are missing after a manual install, run `:helptags ALL`.

### Jump behavior

Set `jump` globally, per mode, or per call. `jump.jumplist` defaults to on; `jump.autojump`, `jump.history`, `jump.register`, and `jump.nohlsearch` default to off. Autojump requires one actual candidate, before `max_targets` truncation. History and register store a literal Vim pattern for the query, not the plugin's pinyin matching logic. `nohlsearch` clears Neovim's native search highlighting.

For Search, `jump.pos` accepts `start` (default), `end`, or `range` (Visual selection). Word and Line retain their own target columns. `jump.offset` counts characters, clamps to the target line, and is ignored for ranges. By default a backward `end` jump attempts to move one character right. `jump.inclusive` temporarily overrides `'selection'` for ranges only; this does not implement Flash's operator-pending motions.

## FAQ

- **Why do some matches lack labels?** Keys that can continue the query are reserved for typing. Refine the query, adjust `labels`, or press `<CR>` to jump to the first ranked match.
- **Why is my target missing?** Check the visible rows, scope, direction, range, and candidate limit. With default matching, skipped characters and typo tolerance are off. Pinyin matching also depends on dictionary coverage; try the literal text.
- **Why does the plugin report missing pinyin data?** Check that the complete checkout, not just `lua/`, is on `runtimepath`. The bundled [dictionary](data/jump-pinyin.txt) comes from [pinyin-data](https://github.com/mozillazg/pinyin-data); see its [MIT license](data/pinyin.LICENSE).
- **Does it take over `/`?** No. Use the explicit Search API or your own mapping.
