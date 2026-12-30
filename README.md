# jump.nvim

[简体中文](README.zh-CN.md) · [Configuration and API reference](docs/reference.md) · Neovim help: `:help jump.nvim`

Navigate Neovim with jump labels and search by literal text, Mandarin pinyin, or Xiaohe double pinyin.

## ✨ Features

- **Search** — type a query, then press a displayed label to jump. Keys that can continue the query are reserved for typing.
- **Word and Line** — jump directly to a word or line, with optional filtering. Line labels appear in the number gutter.
- **Char** — find a literal character with `f`, `F`, `t`, or `T` semantics, then repeat in either direction.
- **Tree-sitter** — select a syntax node or one of its ancestors using labels, or expand a selection without labels.
- **Multiple windows** — search visible text across splits in the current tab.

## 📋 Requirements

- Neovim 0.13 or later.
- Tree-sitter selection requires a parser for the current buffer. The other modes do not require a parser. Flash and Hop are not dependencies.

## 📦 Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  'aevre/jump.nvim',
  main = 'jump',
  opts = {},
  keys = {
    { '<leader>js', function() require('jump').search() end, desc = 'Jump: Search' },
    { '<leader>jw', function() require('jump').word() end, desc = 'Jump: Word' },
    { '<leader>jl', function() require('jump').line() end, desc = 'Jump: Line' },
  },
}
```

For a manual installation, add the complete plugin directory (including `data/`) to `runtimepath`. The plugin does not install default key mappings. You can also run `:JumpSearch`, `:JumpWord`, and `:JumpLine`.

## ⚙️ Configuration

```lua
require('jump').setup({
  input = { default = 'pinyin' },
  search = {
    scope = 'windows',
    label_style = 'overlay',
    on_no_match = 'cancel',
  },
  word = { position = 'start' },
  line = { position = 'nonblank' },
})
```

These are defaults. You can override them globally, per mode, or per call.

When adding a character leaves no matches, `search.on_no_match` controls what happens:

- `'cancel'` (default): End the session without moving the cursor.
- `'jump'`: Jump to the first ranked match for the previous query.

A first-key or prefilled miss never jumps. See the [configuration reference](docs/reference.md#configuration) for all options.

## 🚀 Usage

| Mode        | How to select a target                                                                                                                                                                                               |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Search      | Type a query and press a label, or press `<CR>` for the first ranked result. If an added character leaves no matches, the session cancels by default.                                                                |
| Word        | Press a label at an ASCII word or contiguous Han segment.                                                                                                                                                            |
| Line        | Press a label in the number gutter by default; `label_position = 'left'` displays it at the line start; `'right'` aligns it to the window's right edge. The destination column is independent of the label position. |
| Char        | Type a character, then press a label or `<CR>` for the nearest target. A count selects the Nth target directly.                                                                                                      |
| Tree-sitter | The picker selects the innermost named node immediately. Press `;` to expand, `,` to shrink, a label to select directly, or `<CR>` to confirm.                                                                       |

Press `<Esc>` to cancel. Search does not take over `/` or `?`.

- **Search with too few labels:** Press `<Tab>` to freeze the query and label all shown matches. Press `<BS>` before typing a label to resume the query.
- **Word targets:** Word follows the buffer's `iskeyword`; use `word = { pairs = { '()', '""' } }` to add empty pairs, and `position = 'end'` to land on their last character.
- **Word and Line filters:** Pass `filter = true` or a nonempty `query`. Press `<CR>` to accept the filter before choosing a label.
- **Char labels and repeat:** Char searches the current buffer and jumps as soon as you type a character. Set `char.jump_labels = true` to show labels for visible matches after the first jump. During a lookup, lowercase continues in the original direction and uppercase reverses. Repeats wrap at either end. Set `multi_line = false` to search only the current line.
- **Tree-sitter labels:** Labels appear inline at node boundaries. Expanding and shrinking wrap at either end. Press `<Esc>` to restore the original cursor position or Visual selection.

Map Char and Tree-sitter in Normal and Visual modes (`n` and `x`), not operator-pending mode.

## 📡 API

| Function                                                                 | Purpose                                                             |
| ------------------------------------------------------------------------ | ------------------------------------------------------------------- |
| `setup(opts?)`                                                           | Set global and per-mode options.                                    |
| `search(opts?)`, `word(opts?)`, `line(opts?)`                            | Start a jump session.                                               |
| `jump({ mode = ..., ... })`                                              | Dispatch to Search, Word, or Line.                                  |
| `char({ kind = key, ... })`                                              | Find or repeat a literal character motion.                          |
| `treesitter()`, `treesitter_pick(opts?)`                                 | Select or expand a syntax node, with optional labels.               |
| `treesitter_search(opts?)`                                               | Search visible text in the current window and select a syntax node. |
| `cancel()`                                                               | Cancel the active jump session.                                     |
| `register_input(name, provider)`, `register_double_pinyin(name, scheme)` | Register input schemes.                                             |

See the [API reference](docs/reference.md#api) for return values and extension contracts.

## 💡 Examples

```lua
local jump = require('jump')

-- Find 中文 with Xiaohe and jump to the selected match.
jump.search({ input = { default = 'xiaohe' }, query = 'vswf' })

-- Enable syntax-node labels on S in Normal and Visual modes.
vim.keymap.set({ 'n', 'x' }, 'S', jump.treesitter_pick, { desc = 'Jump: syntax node' })
```

The [examples](docs/reference.md#examples) include optional `f`/`t` mappings and a custom double-pinyin layout.

## 🌈 Highlights

- `JumpSearchLabel` styles Search labels.
- `JumpBackdrop` dims surrounding text in Search and Word.

Override the colorscheme groups or set `highlights.label` and `highlights.backdrop` in `setup()`. See [highlight defaults](docs/reference.md#highlights).

The bundled dictionary comes from [pinyin-data](https://github.com/mozillazg/pinyin-data) under the [MIT license](data/pinyin.LICENSE).
