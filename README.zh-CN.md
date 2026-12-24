# jump.nvim

[English](README.md)

面向 Neovim **0.13+** 的跳转插件，提供三种独立交互：Flash 风格的 Search，以及 Hop 风格的 Word 和 Line。支持字面输入、中文全拼和小鹤双拼，不依赖 Flash 或 Hop。

## 安装

保留完整的 `jump.nvim` 目录（包括 `data/`），将项目根目录加入 `runtimepath`。把 `/path/to/jump.nvim` 替换为本地项目路径，例如在 `init.lua` 中配置：

```lua
vim.opt.runtimepath:prepend('/path/to/jump.nvim')
local jump = require('jump')
jump.setup({})

vim.keymap.set('n', '<leader>js', function() jump.search() end, { desc = 'Jump: search' })
vim.keymap.set('n', '<leader>jw', function() jump.word() end, { desc = 'Jump: word' })
vim.keymap.set('n', '<leader>jl', function() jump.line() end, { desc = 'Jump: line' })
```

## 使用方法

| 模式 | 操作 | 标签目标 |
| --- | --- | --- |
| Search 搜索 | 输入查询后直接按屏幕上的标签跳转，无需回车。可能延续查询的键不会被显示为标签。 | 匹配内容的起点。 |
| Word 单词 | 直接输入显示的标签；可用 `filter = true`（或预填 `query`）进入筛选。 | ASCII 单词或汉字段。 |
| Line 行 | 直接输入显示的标签；可用 `filter = true`（或预填 `query`）进入筛选。 | 行内配置的目标列，不是筛选命中位置。 |

Search 中，`<CR>` 可直接跳到首选匹配，不会进入标签选择。Search 只分配单键标签，缩小查询时会尽量保留原位置的标签。Word 和 Line 设置 `filter = true` 后直接进入筛选，按 `<CR>` 确认筛选并选择标签；传入 `query` 可预填筛选内容。按 `<Esc>` 取消，不执行跳转。预览高亮标记当前第一个可选目标，不会移动光标。

Word 默认把连续的 ASCII 字母、数字和下划线识别为一个单词，把连续汉字识别为一个汉字段。空白、标点和 ASCII 单词与汉字之间的边界会切分目标。默认只按连续字符切分，不做语言学分词；如需词典边界，请使用更窄的 `range` 或自行编写候选收集器。

### 查询示例

| `input.default` | 输入 | 匹配 |
| --- | --- | --- |
| `english` | `config` | 字面 `config`，默认不区分大小写。 |
| `pinyin`（默认） | `zhongwen`、`nihao`、`shurufa` | `中文`、`你好`、`输入法`。 |
| `pinyin` | `api中文` 或 `apizhongwen` | `API中文` 等中英文混合文本。 |
| `pinyin` | `chongqing` | `重庆`，使用「重」的另一个读音。 |
| `xiaohe` | `vswf`、`nihk`、`isqk` | 小鹤双拼匹配 `中文`、`你好`、`重庆`。 |

全拼和双拼也接受字面查询。输入拼音时不加声调符号或数字，全拼用 `v` 表示 `ü`。开启部分匹配时，全拼 `zhongw` 或双拼 `vsw` 都可以匹配 `中文`。词典提供单字的多个读音，不会根据上下文判断实际读音。

```lua
local jump = require('jump')
jump.search({ input = { default = 'xiaohe' }, query = 'vswf' })
-- 也可在另一个映射或命令中调用：
-- jump.word({ filter = true, query = 'zhongwen' })
-- jump.line({ filter = true, input = { default = 'xiaohe' }, query = 'vswf' })
```

### 自定义双拼方案

小鹤是随插件发布的可选方案，首次选用时才加载，无需另装插件。旧名称 `double_pinyin` 仍是 `xiaohe` 的别名。其他方案可用同样的映射表接口注册：

```lua
local jump = require('jump')
jump.register_double_pinyin('my_shuangpin', {
  initial = { zh = 'a' },
  final = { ong = 'b', en = 'c' },
  zero = { ai = 'dd' },
})
jump.setup({ input = { default = 'my_shuangpin' } })
```

这是演示用的部分映射：输入 `abwc` 匹配 `中文`，`dd` 匹配 `爱`。日常使用请补全方案的键位。`initial`、`final` 映射为一个小写 ASCII 字母或 `;`，`zero` 将整个零声母音节映射成两个键。未配置的单字母声母沿用本身，缺少完整映射的音节被跳过，`ü` 写作 `v`。各方案保留字面匹配，并共用多音字词典。映射表无法表达的规则可用 `register_input()`。

## 配置

配置优先级由低到高：内置默认值 → `setup()` 顶层配置 → `search`、`word` 或 `line` 模式配置 → 单次调用配置。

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

- **范围与方向：** Search 默认跨当前标签页的普通分屏；Word 和 Line 默认只看当前窗口，可通过 `scope = 'windows'` 开启跨分屏。`window` 扫描当前窗口的可见行；`windows` 扫描当前标签页各窗口的可见行。`range = { first, last }` 与可见范围取交集，行号从 1 开始且包含两端。`forward` 和 `backward` 以各窗口自己的光标位置为准。
- **窗口排除：** `scope = 'windows'` 时，`exclude` 接受 `filetype` 字符串或 `function(win)`；返回 `true` 就跳过该窗口，包括起始窗口。默认排除 `notify`、`cmp_menu`、`noice` 和 `flash_prompt`。例如 `search = { exclude = { 'neo-tree', function(win) return vim.wo[win].diff end } }`。自定义列表替换默认列表，`{}` 清空规则，但其他窗口仍须是可聚焦、普通缓冲区的非浮动分屏。`scope = 'window'` 不应用排除列表。
- **匹配：** 默认启用连续的精确、前缀和子串匹配。`matcher.max_gap` 指定最多可跳过多少个文本字符；`fuzzy = true` 允许一次字面字符替换。`segmented = true` 将单引号视为编码分界，例如 `xi'an`。可用 `matcher.rank` 设置 `exact`、`prefix`、`substring`、`noncontiguous`、`fuzzy` 的分数；越小越优先，`false` 禁用该类型。
- **标签：** `labels` 使用不重复的 ASCII 字母或数字，优先使用的键排在前面。`max_targets` 限制候选数量，两个字节数配置限制查询及匹配器处理的文本长度。
- **Word 位置：** `word_position` 可设为 `start` 或 `end`；`end` 落在最后一个字符，不是词尾之后。
- **Line 位置：** `position` 可设为 `first`（行首）、`nonblank`（首个非空白字符）、`middle`（行中）或从 1 开始的字符列。`include_empty` 控制是否包含空白行，`include_current` 控制是否包含起始窗口的光标行。筛选匹配整行，每个窗口中一行最多只分配一个目标。
- **提示：** 默认不向消息区输出逐键提示，以免被通知插件重复弹出。需要在消息区查看查询或标签前缀时，可设置 `prompt = true`（例如 `search = { prompt = true }`）。
- **Search 标签样式：** `search = { label_style = 'inline' }` 将标签插入匹配末尾，不遮住后续文字，但会把后续文字向右推。默认值为 `'overlay'`；Word 和 Line 不受影响。
- **显示：** Search 和 Word 默认用 `JumpBackdrop` 压暗范围内的文字（将主题的 `Comment` 前景色向背景色混合 25%）；可用 `highlights.backdrop` 替换高亮组，标签和匹配高亮保持醒目；可分别用 `search.backdrop = false` 或 `word.backdrop = false` 关闭。Search 默认将标签显示在匹配末尾，使用独立的 `JumpSearchLabel`（默认浅蓝底、加粗深蓝字）；预览用 `IncSearch` 高亮匹配文本。Word 在跳转目标处显示标签；Line 将标签放在行号栏，不覆盖正文，即使未开启行号也会显示。Line 会在会话期间临时接管窗口的 `statuscolumn`，结束后恢复。`highlights` 的 `match`、`label`、`preview`、`selected` 分别指定匹配、标签、预览和选中反馈的高亮组名称。可用 `vim.api.nvim_set_hl()` 自定义组，设 `preview = false` 可关闭当前候选的预览高亮。

## 可选的 Char 和 Tree-sitter 映射

插件不默认绑定任何键。需要时可自行映射：

```lua
local jump = require('jump')
for _, key in ipairs({ 'f', 'F', 't', 'T', ';', ',' }) do
  vim.keymap.set({ 'n', 'x' }, key, function() jump.char({ kind = key }) end)
end
vim.keymap.set({ 'n', 'x' }, 'S', jump.treesitter)
```

`char({ kind = ... })` 读取一个区分大小写的字面字符。按标签选目标，或按 `<CR>` 跳到最近处；带计数时直接跳第 N 个目标。默认查找当前窗口中可见且未折叠的行，可在 `setup()` 中用 `char = { multi_line = false }` 限制为当前行。`;` 和 `,` 分别沿上次成功查找的原方向和反方向继续，不用选标签。

`treesitter()` 选中光标处的语法节点，或扩大已有的 Visual 选区。它使用 Neovim 自带的选择器，但需要当前缓冲区已有解析器。两个 API 都不作为操作符等待模式的 motion；只映射 `n`／`x`，原生 `df`、`ct` 和 `.` 不受影响。

## Lua API

| 调用 | 行为 |
| --- | --- |
| `jump.setup(opts?)` | 设置全局及各模式的默认配置。 |
| `jump.search(opts?)`、`jump.word(opts?)`、`jump.line(opts?)` | 启动指定模式。成功时返回 `Jump.Target`；取消或已有会话时返回 `nil` 和原因；错误会抛出。 |
| `jump.cancel()` | 请求取消当前会话。 |
| `jump.register_double_pinyin(name, scheme)` | 按声母、韵母和零声母映射注册双拼方案。 |
| `jump.register_input(name, provider)` | 注册一个唯一命名的输入方案，通过 `input.default` 选用。 |

目标包含 `buf`、`win`、`row`、`col`、`type`，也可能包含 `label` 和 `match`。`row`、`col` 均从 0 开始，`col` 是 UTF-8 **字节**列。`Jump.MatchResult` 的 `col`、`end_col` 是从 0 开始的字节范围，不包含 `end_col`；另有 `kind`、`score` 和 `scheme`。

自定义输入方案实现 `codes(char, codepoint)`，返回单个字符的一组 UTF-8 编码；返回 `{}` 表示只保留始终可用的字面形式。可选的 `query(query)` 用于规范化查询。自定义匹配器通过 `match(text, query, opts)` 配置，返回 `Jump.MatchResult[]`，其中位置相对于传入的文本。完整接口见 [LuaLS 类型](lua/jump/types.lua)。

在 Neovim 中可用 `:help jump.nvim-zh` 查看中文帮助，或用 `:help jump.nvim` 查看英文帮助。手动安装后若找不到帮助标签，执行 `:helptags ALL`。

### 跳转行为

`jump` 可在顶层、模式配置或单次调用中设置。`jump.jumplist` 默认开启；`jump.autojump`、`jump.history`、`jump.register`、`jump.nohlsearch` 默认关闭。自动跳转只在范围内实际只有一个候选时触发，不受 `max_targets` 截断影响。历史和寄存器保存字面查询的 Vim 模式，不保存拼音引擎的匹配逻辑；`nohlsearch` 清除的是 Neovim 原生搜索高亮。

Search 的 `jump.pos` 支持 `start`（默认）、`end` 和 `range`（Visual 选区）。Word 和 Line 保留各自的目标列。`jump.offset` 按字符移动、限制在目标行内，`range` 时不生效；未设偏移量时，向后跳到匹配末尾会尝试右移一字符。`jump.inclusive` 仅用于 `range`，临时覆盖 `'selection'`，离开 Visual 后恢复；不提供 Flash 的 operator-pending motion 行为。

## 常见问题

- **为什么有些匹配没有标签？** 能继续匹配查询的键不会用于标签。如果可用键太少，可继续缩小查询、调整 `labels`，或按 `<CR>` 跳到首选匹配。
- **为什么找不到目标？** 检查可见行、窗口范围、方向、行号范围及候选数限制。默认不能跳过字符，也不容许拼写错误。拼音匹配还取决于词典覆盖范围，可试试直接输入原文。
- **为什么提示缺少拼音数据？** 请确认加入 `runtimepath` 的是完整项目根目录，而不只是 `lua/`。插件内置的[词典](data/jump-pinyin.txt)来自 [pinyin-data](https://github.com/mozillazg/pinyin-data)，采用 [MIT 许可](data/pinyin.LICENSE)。
- **会接管 `/` 吗？** 不会。请使用 Search API 或自行映射。
