# jump.nvim

[English](README.md) · [配置与 API 手册](docs/reference.zh-CN.md) · Neovim 帮助：`:help jump.nvim-zh`

在 Neovim 中用标签快速跳转，支持字面搜索、中文全拼和小鹤双拼。

## ✨ 功能

- **Search 搜索**：输入查询后直接按标签跳转。能延续查询的键会保留给输入。
- **Word 单词与 Line 行**：直接跳到单词或行，也可先筛选。Line 标签显示在行号栏。
- **Char 字符查找**：按 `f`、`F`、`t`、`T` 的规则查找字面字符，并可沿任一方向重复查找。
- **Tree-sitter**：按标签选择语法节点或祖先节点，也可以不显示标签，直接扩大选区。
- **跨窗口跳转**：搜索当前标签页各分屏中的可见文本。

## 📋 环境要求

- Neovim 0.13 或更高版本。
- Tree-sitter 选区需要当前缓冲区已有解析器，其他模式不需要。不依赖 Flash 或 Hop。

## 📦 安装

使用 [lazy.nvim](https://github.com/folke/lazy.nvim)：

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

手动安装时，将完整的插件目录（包括 `data/`）加入 `runtimepath`。插件不默认绑定按键，也可直接运行 `:JumpSearch`、`:JumpWord` 和 `:JumpLine`。

## ⚙️ 配置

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

以上为默认值，可在全局、模式或单次调用中覆盖。

追加字符后无匹配时，由 `search.on_no_match` 决定后续行为：

- `'cancel'`（默认）：退出搜索，光标不动。
- `'jump'`：跳到上一段有效查询的首选匹配。

首键或预填查询就无匹配时，两种配置都不跳转。完整选项见[配置手册](docs/reference.zh-CN.md#配置)。

## 🚀 使用方法

| 模式        | 如何选择目标                                                                                                                       |
| ----------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| Search      | 输入查询后按标签，或按 `<CR>` 跳到首选匹配。追加字符后无匹配时，默认退出。                                                         |
| Word        | 按标签跳到 ASCII 单词或连续汉字段。                                                                                                |
| Line        | 默认按行号栏中的标签；`label_position = 'left'` 可把标签显示在行首；`'right'` 可把标签对齐到窗口最右侧。落点列与标签显示位置无关。 |
| Char        | 输入字符后按标签，或按 `<CR>` 跳到最近处；带计数时直接跳到第 N 个目标。                                                            |
| Tree-sitter | 标签选择会立即选中最内层命名节点。按 `;` 扩大、`,` 缩小，按标签直接选中对应范围，或按 `<CR>` 确认。                                |

按 `<Esc>` 取消。Search 不接管 `/` 或 `?`。

- **Search 标签太少时**：按 `<Tab>` 锁定查询，为显示的匹配分配标签；未输入标签时按 `<BS>` 可返回继续输入。
- **Word 目标**：Word 遵循当前缓冲区的 `iskeyword`；可用 `word = { pairs = { '()', '""' } }` 增加空配对，并用 `position = 'end'` 落到目标末字符。
- **Word 和 Line 筛选**：传入 `filter = true` 或非空 `query`。按 `<CR>` 确认筛选后再选标签。
- **Char 标签和重复查找**：默认在当前缓冲区全文查找，输入字符后直接跳转。设 `char.jump_labels = true` 可在首次跳转后显示可见匹配的标签。连跳时，小写沿首次查找方向继续，大写反向，到达边界后循环；`multi_line = false` 则只查当前行。
- **Tree-sitter 标签选择**：标签显示在节点边界。扩大和缩小选区都可循环。按 `<Esc>` 恢复原光标位置或 Visual 选区。

Char 和 Tree-sitter 可映射到普通与 Visual 模式（`n` 和 `x`），不用于操作符等待模式。

## 📡 API

| 函数                                                                     | 用途                                         |
| ------------------------------------------------------------------------ | -------------------------------------------- |
| `setup(opts?)`                                                           | 设置全局和各模式的配置。                     |
| `search(opts?)`、`word(opts?)`、`line(opts?)`                            | 启动指定的跳转会话。                         |
| `jump({ mode = ..., ... })`                                              | 按模式调用 Search、Word 或 Line。            |
| `char({ kind = key, ... })`                                              | 查找字面字符或重复上次字符查找。             |
| `treesitter()`、`treesitter_pick(opts?)`                                 | 直接选择或扩大语法选区，也可以通过标签选择。 |
| `treesitter_search(opts?)`                                               | 搜索当前窗口的可见文本并选择语法节点。       |
| `cancel()`                                                               | 取消活动的跳转会话。                         |
| `register_input(name, provider)`、`register_double_pinyin(name, scheme)` | 注册输入方案。                               |

返回值和扩展接口见 [API 手册](docs/reference.zh-CN.md#api)。

## 💡 示例

```lua
local jump = require('jump')

-- Find 中文 with Xiaohe and jump to the selected match.
jump.search({ input = { default = 'xiaohe' }, query = 'vswf' })

-- Enable syntax-node labels on S in Normal and Visual modes.
vim.keymap.set({ 'n', 'x' }, 'S', jump.treesitter_pick, { desc = 'Jump: syntax node' })
```

更多[示例](docs/reference.zh-CN.md#示例)包括可选的 `f` / `t` 映射和自定义双拼方案。

## 🌈 高亮

- `JumpSearchLabel` 用于 Search 标签。
- `JumpBackdrop` 用于压暗 Search 和 Word 中的周围文字。

可以自定义高亮组，或在 `setup()` 中设置 `highlights.label`、`highlights.backdrop`。详见[默认高亮](docs/reference.zh-CN.md#高亮)。

内置词典来自 [pinyin-data](https://github.com/mozillazg/pinyin-data)，采用 [MIT 许可](data/pinyin.LICENSE)。
