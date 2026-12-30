# jump.nvim reference

[简体中文](reference.zh-CN.md) · [README](../README.md) · `:help jump.nvim`

- [Configuration](#configuration)
- [Usage](#usage)
- [API](#api)
- [Examples](#examples)
- [Highlights](#highlights)

## Configuration

Options merge from lowest to highest precedence: built-in defaults → top-level `setup()` options → the mode section (`search`, `word`, `line`, `char`, or `treesitter`) → per-call options. The `treesitter` section configures `treesitter_pick()`, not the label-free `treesitter()` selector.

### Shared options

| Option                               | Default                                       | Description                                                                                                                                                                                                                        |
| ------------------------------------ | --------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `input.default`                      | `'pinyin'`                                    | Input scheme for Search and Word/Line filters. Use `'english'`, `'pinyin'`, `'xiaohe'`, its alias `'double_pinyin'`, or a registered scheme.                                                                                       |
| `input.case_sensitive`               | `false`                                       | Make literal matching case-sensitive.                                                                                                                                                                                              |
| `scope`                              | `'windows'` for Search; `'window'` otherwise  | Scan visible rows in the current window or eligible splits in the current tab. Char always uses the current window.                                                                                                                |
| `exclude`                            | `notify`, `cmp_menu`, `noice`, `flash_prompt` | Exact filetypes or `function(win)` predicates for multi-window scope, including the origin. A custom list replaces the defaults; `{}` clears them. Other windows must still be focusable, non-floating splits with normal buffers. |
| `direction`                          | `'both'`                                      | Use `'forward'` or `'backward'` relative to each window's cursor in Search, Word, and Line.                                                                                                                                        |
| `range`                              | `nil`                                         | Restrict rows to `{ first, last }`, inclusive and 1-based.                                                                                                                                                                 |
| `labels`                             | `'asdfghjklqwertyuiopzxcvbnm'`                | Unique ASCII letters or digits, preferred keys first.                                                                                                                                                                              |
| `max_targets`                        | `300`                                         | Limit the displayed candidate list.                                                                                                                                                                                                |
| `max_line_bytes` / `max_query_bytes` | `2048` / `64`                                 | Limit text passed to the matcher and the query length, in bytes.                                                                                                                                                                   |
| `preview`                            | `true`                                        | Highlight the first ranked candidate in Search, Word, Line, and Char. The Tree-sitter picker uses the actual Visual selection instead.                                                                                             |
| `backdrop`                           | Search, Word, and Char                        | Dim surrounding text. Before Char reads a character, dim the visible area in the motion direction. See [Highlights](#highlights).                                                                                                                                                                      |
| `prompt`                             | `false`                                       | Show the live query or label prefix in the message area.                                                                                                                                                                           |
| `query`                              | `nil`                                         | Prefill Search or start Word/Line with a filter.                                                                                                                                                                                   |
| `highlights` / `jump`                | See below                                     | Customize highlight groups and jump behavior.                                                                                                                                                                                      |

### Matching

- `matcher.partial = true` accepts an incomplete trailing syllable; `matcher.segmented = false` can be set to `true` to treat apostrophes as encoding boundaries, as in `xi'an`.
- `matcher.max_gap = 0` requires contiguous text; raise it to allow skipped characters. `matcher.fuzzy = false` can be set to `true` to allow one literal substitution.
- `matcher.rank` overrides scores for `exact`, `prefix`, `substring`, `noncontiguous`, and `fuzzy`. Lower scores rank first; `false` disables that kind. After score, ranking prefers the current window, then row and column distance.

#### Custom matcher: `match`

`match` defaults to `nil`, which uses the built-in matcher. Set `match = function(text, query, opts) ... end` to replace it in Search and Word/Line filters. Unlike `matcher`, which tunes the built-in matcher, `match` bypasses it: literal and pinyin matching are not added automatically.

The callback receives the text to match (a line or a Word segment), the query, and the resolved options. Return `{}` when there are no matches, or a list of `Jump.MatchResult` items with `col`, `end_col`, `kind`, `score`, and `scheme`. Columns are zero-based UTF-8 byte offsets relative to `text`; `end_col` is exclusive and lower scores rank first.

### Mode options

| Mode        | Options                                                                                                                                                                                                               |
| ----------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Search      | `label_style` controls label placement. `on_no_match` controls what happens when an added character leaves no matches.                                                                                                |
| Word        | `filter = false` starts with labels; `true` starts with query entry. `position = 'start'` or `'end'` lands on the first or last character; `pairs` adds empty pairs such as `()` or `""`. |
| Line        | `filter = false`; `position = 'nonblank'` can be `'first'`, `'middle'`, `'end'`, or a 1-based character column. `label_position = 'gutter'` (default), `'left'`, or `'right'` controls label placement in the gutter, at the line start, or at the window's right edge. |
| Char        | `multi_line = true` searches the current buffer. Set `false` for the current line only. An explicit `count` or a mapping count selects the Nth target directly.                                                      |
| Tree-sitter | The picker uses `labels`, `max_targets`, `prompt`, and `highlights.label`. It selects ranges in the current buffer.                                                                                                   |

#### Search labels and failed queries

- `label_style = 'overlay'` (default): Draw labels over the text after matches.
- `label_style = 'inline'`: Shift displayed text instead of covering it.

When adding a character leaves no matches:

- `on_no_match = 'cancel'` (default): End the session without moving the cursor.
- `on_no_match = 'jump'`: Jump to the first ranked match for the previous query.

A first-key or prefilled miss never jumps.

### Jump behavior

`jump.jumplist = true` records the origin for Search, Word, and Line, and for Char jumps to another line. `jump.autojump = false` can be enabled in Search, Word, or Line to jump when exactly one candidate exists before `max_targets` truncation.

Search supports `jump.pos = 'start'` (default), `'end'`, and `'range'` (Visual selection). Word and Line use their own target columns. `jump.offset` counts characters and stays on the destination line; range selections ignore it. If unset, a backward Search jump to the match end attempts to move one character right. For Search range selections, `jump.inclusive` temporarily overrides `'selection'` and restores it when leaving Visual mode.

`jump.history`, `jump.register`, and `jump.nohlsearch` default to `false`. The first two store the query as a literal Vim pattern, not a replay of pinyin matching. `nohlsearch` clears native search highlighting after a jump.

## Usage

### Input schemes

| Scheme    | Example query → text                                                 |
| --------- | -------------------------------------------------------------------- |
| `english` | `config` → `config`                                                  |
| `pinyin`  | `zhongwen` → `中文`, `chongqing` → `重庆`, `apizhongwen` → `API中文` |
| `xiaohe`  | `vswf` → `中文`, `nihk` → `你好`, `isqk` → `重庆`                    |

Pinyin schemes also accept literal text. Omit tones and use `v` for `ü` in full pinyin. Partial queries such as `zhongw` or `vsw` can match `中文`. The dictionary provides readings per character, not context-sensitive pronunciation.

### Selecting targets

- **Search:** type a query, then a label or `<CR>` for the first ranked match. Keys that can extend the query are not offered as labels. If too few labels are available, press `<Tab>` to freeze the query and label all shown matches. Press `<BS>` before typing a label to resume the query. A preview does not move the cursor.
- **Word:** Vim's current `iskeyword` defines non-Han keyword runs; contiguous Han characters form separate runs. Empty configured pairs such as `()` or `""` can also be targets. This is not dictionary segmentation. In filter mode, Word matches each segment; Line matches the whole line and offers at most one target per line per window. Press `<CR>` to accept a filter before choosing a label.
- **Line:** labels use the number gutter by default. Set `label_position = 'left'` to display them at the line start, or `'right'` to align them to the window's right edge. The original `'statuscolumn'` is restored when the session ends.

#### Char

Char matching is literal and case-sensitive.

- `f` / `F`: Find the character forward or backward and land on it.
- `t` / `T`: Stop just before the forward match or just after the backward match.
- `char.jump_labels = true`: Jump first, then label other visible matches. `<CR>` accepts the current landing. Counts and macro recording or playback disable labels.
- While the lookup is visible, the lowercase key in the same motion family or `;` continues in the original direction; uppercase or `,` reverses. For example, after `Fx`, `f` continues backward and `F` moves forward.
- Char starts without wrapping. A reverse action can enable wrapping when the match checked by that action crosses the position before the action.
- Visible matches and the backdrop stay highlighted after the jump. `<Esc>` dismisses them and keeps the current landing.

#### Tree-sitter

`treesitter_pick()` immediately selects the innermost named node and draws inline labels at node boundaries.

- `;` / `,`: Expand or shrink the selection, wrapping at either end.
- Label: Select the corresponding node directly.
- `<CR>`: Confirm the current selection.
- `<Esc>`: Restore the original cursor position or Visual selection.

`treesitter()` selects or expands directly without labels. Both functions require a parser for the current buffer.

`treesitter_search()` uses the `search` configuration and input schemes, limited to visible text in the current window. `<Tab>` freezes the query and labels the smallest named nodes covering the full matches, once per node. `<CR>` selects the first node; `<Esc>` preserves the cursor and selection. Returns the selected target or `nil`, with a reason if the parser is missing.

Char and Tree-sitter are Normal/Visual APIs, not operator-pending motions. Bind them in `n` and `x` to leave native operators such as `df`, `ct`, and dot repeat intact.

## API

All functions below are exported by `require('jump')`.

| Function                                                                   | Return value or contract                                                                                                                                  |
| -------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `setup(opts?)`                                                             | Set defaults.                                                                                                                                             |
| `search(opts?)`, `word(opts?)`, `line(opts?)`, `jump({ mode = ..., ... })` | Return a `Jump.Target` on success or `nil` on cancellation or no target. A busy session also returns a reason. `mode` is `search`, `word`, or `line`.     |
| `char({ kind = key, ... })`                                                | Return a target or `nil`, with a reason for unsupported mode or an active session. `kind` is `f`, `F`, `t`, `T`, `;`, or `,`.                             |
| `treesitter()`, `treesitter_pick(opts?)`                                   | Return `true` on success; otherwise `false`, with a reason when available.                                                                                |
| `treesitter_search(opts?)` | Search visible text in the current window and select a syntax node. |
| `cancel()`                                                                 | Return whether cancellation was requested for an active session.                                                                                          |
| `register_input(name, provider)`                                           | Register a unique name. `codes(char, codepoint)` returns nonempty encoding strings (or `{}` for literal only); optional `query(text)` normalizes queries. |
| `register_double_pinyin(name, scheme)`                                     | Register initial, final, and zero-initial maps. See [Examples](#examples).                                                                                |

A target has `buf`, `win`, `row`, `col`, `type`, and optional `label` and `match`. Rows and columns are zero-based; columns are UTF-8 byte offsets. `match` has a line-relative, end-exclusive range (`col`, `end_col`), `kind`, `score`, and `scheme`. See [Custom matcher](#custom-matcher-match) and the [LuaLS types](../lua/jump/types.lua).

## Examples

### Char and Tree-sitter mappings

```lua
local jump = require('jump')
for _, key in ipairs({ 'f', 'F', 't', 'T', ';', ',' }) do
  vim.keymap.set({ 'n', 'x' }, key, function() jump.char({ kind = key }) end)
end
vim.keymap.set({ 'n', 'x' }, 'S', jump.treesitter_pick)
```

### Filter lines and exclude windows

```lua
local jump = require('jump')
jump.line({ query = 'zhongwen', position = 'first' })
jump.search({ exclude = { 'notify', 'neo-tree', function(win) return vim.wo[win].diff end } })
```

### Register a double-pinyin layout

```lua
local jump = require('jump')
jump.register_double_pinyin('my_shuangpin', {
  initial = { zh = 'a' },
  final = { ong = 'b', en = 'c' },
  zero = { ai = 'dd' },
})
jump.setup({ input = { default = 'my_shuangpin' } })
```

This sample maps `abwc` to `中文` and `dd` to `爱`. For a complete layout, supply its initial and final maps (one lowercase ASCII letter or `;` per entry) and zero-initial map (two keys per syllable). Unlisted single-letter initials keep their own key. Syllables without complete mappings are skipped. Custom layouts use the bundled dictionary and retain literal matching.

## Highlights

| Setting               | Default group                              | Used for                                      |
| --------------------- | ------------------------------------------ | --------------------------------------------- |
| `highlights.match`    | `Search`                                   | Matched text.                                 |
| `highlights.label`    | `IncSearch`; Search uses `JumpSearchLabel` | Target labels.                                |
| `highlights.preview`  | `Visual`; Search uses `IncSearch`          | First ranked candidate.                       |
| `highlights.backdrop` | `JumpBackdrop`                             | Surrounding text, enabled in Search, Word, and Char. |

`JumpSearchLabel` uses bold dark text on a pink background by default. `JumpBackdrop` blends the `Comment` foreground 25% toward the background. Define custom groups with `vim.api.nvim_set_hl()` or change the group names via `highlights`. Tree-sitter ranges are shown using Neovim's Visual selection.

If a target is missing, check the visible rows, window scope, direction, and candidate limit. For pinyin, try literal text to rule out missing dictionary readings. If Neovim reports missing pinyin data, check that the complete plugin directory is on `runtimepath`.

If `:help jump.nvim` is unavailable after manual installation, run `:helptags ALL`.
