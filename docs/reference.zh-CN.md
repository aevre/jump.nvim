# jump.nvim 参考手册

[English](reference.md) · [README](../README.zh-CN.md) · `:help jump.nvim-zh`

- [配置](#配置)
- [使用方法](#使用方法)
- [API](#api)
- [示例](#示例)
- [高亮](#高亮)

## 配置

配置优先级由低到高：内置默认值 → `setup()` 顶层选项 → 模式配置（`search`、`word`、`line`、`char` 或 `treesitter`）→ 单次调用选项。`treesitter` 配置用于 `treesitter_pick()`，不影响不带标签的 `treesitter()`。

### 通用选项

| 选项                                 | 默认值                                        | 说明                                                                                                                                                         |
| ------------------------------------ | --------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `input.default`                      | `'pinyin'`                                    | Search 及 Word/Line 筛选的输入方案。支持 `'english'`、`'pinyin'`、`'xiaohe'`、小鹤的别名 `'double_pinyin'`，以及自定义方案。                                 |
| `input.case_sensitive`               | `false`                                       | 字面匹配是否区分大小写。                                                                                                                                     |
| `scope`                              | Search 为 `'windows'`，其他为 `'window'`      | 扫描当前窗口或当前标签页中符合条件的分屏的可见行。Char 始终只在当前窗口查找。                                                                                |
| `exclude`                            | `notify`、`cmp_menu`、`noice`、`flash_prompt` | 多窗口模式中排除的文件类型或 `function(win)` 谓词，也适用于起始窗口。自定义列表替换默认值，`{}` 清空规则。其他窗口仍须是可聚焦、使用普通缓冲区的非浮动分屏。 |
| `direction`                          | `'both'`                                      | Search、Word 和 Line 可设为 `'forward'` 或 `'backward'`，以各窗口自己的光标为准。                                                                            |
| `range`                              | `nil`                                         | 将可见行限制在 `{ first, last }` 内；行号从 1 开始，包含两端。                                                                                               |
| `labels`                             | `'asdfghjklqwertyuiopzxcvbnm'`                | 不重复的 ASCII 字母或数字，优先使用的键排在前面。                                                                                                            |
| `max_targets`                        | `300`                                         | 限制显示的候选数。                                                                                                                                           |
| `max_line_bytes` / `max_query_bytes` | `2048` / `64`                                 | 限制送入匹配器的文本长度和查询长度，单位为字节。                                                                                                             |
| `preview`                            | `true`                                        | 高亮 Search、Word、Line 和 Char 的首选候选。Tree-sitter 标签选择使用实际的 Visual 选区。                                                                     |
| `backdrop`                           | Search、Word 和 Char 开启                     | 压暗周围文字。Char 在读取字符前压暗对应方向的可见区域。见[高亮](#高亮)。                                                                                                                      |
| `prompt`                             | `false`                                       | 在消息区显示当前查询或标签前缀。                                                                                                                             |
| `query`                              | `nil`                                         | 预填 Search 查询，或让 Word/Line 直接进入筛选。                                                                                                              |
| `highlights` / `jump`                | 见下文                                        | 自定义高亮组和跳转行为。                                                                                                                                     |

### 匹配选项

- `matcher.partial = true` 允许末尾音节未输入完整；`matcher.segmented` 默认关闭，开启后把单引号视为编码分界，如 `xi'an`。
- `matcher.max_gap = 0` 要求文本连续匹配，增大该值可允许跳过字符。`matcher.fuzzy` 默认关闭，开启后允许一次字面字符替换。
- `matcher.rank` 可覆盖 `exact`、`prefix`、`substring`、`noncontiguous` 和 `fuzzy` 的分数。越小越优先，`false` 禁用该类型。分数相同则优先当前窗口，再比较行距和列距。

#### 自定义匹配器：`match`

`match` 默认为 `nil`，使用内置匹配器。设置 `match = function(text, query, opts) ... end` 可以替换 Search 和 Word／Line 筛选的匹配逻辑。`matcher` 只是调整内置匹配器；设置 `match` 则会绕过它，不会自动叠加内置的字面或拼音匹配。

回调接收待匹配文本（整行或 Word 字段）、查询和合并后的配置。无匹配时返回 `{}`；有匹配时返回 `Jump.MatchResult` 列表，每项包含 `col`、`end_col`、`kind`、`score` 和 `scheme`。列是相对于 `text` 的从 0 开始的 UTF-8 字节偏移，`end_col` 不包含在范围内，分数越小越优先。

### 模式选项

| 模式        | 选项                                                                                                                                                                            |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Search      | `label_style` 控制标签如何显示；`on_no_match` 控制追加字符后无匹配时的行为。                                                                                                    |
| Word        | `filter = false` 直接显示标签，设为 `true` 先输入筛选条件。`position = 'start'` 或 `'end'` 分别落在首字符或末字符；`pairs` 可增加 `()`、`""` 等空配对。 |
| Line        | `filter = false`；`position = 'nonblank'` 也可设为 `'first'`、`'middle'`、`'end'` 或从 1 开始的字符列。`label_position = 'gutter'`（默认）、`'left'` 或 `'right'` 控制标签显示在行号栏、行首或窗口最右侧。 |
| Char        | `multi_line = true` 查找当前缓冲区全文，设为 `false` 则只查当前行。显式 `count` 或映射前的计数直接选择第 N 个目标。                                                           |
| Tree-sitter | 标签选择支持 `labels`、`max_targets`、`prompt` 和 `highlights.label`，仅在当前缓冲区选择语法范围。                                                                              |

#### Search 标签与无匹配处理

- `label_style = 'overlay'`（默认）：在匹配末尾覆盖显示标签。
- `label_style = 'inline'`：后续文字右移，不被标签遮挡。

追加字符后无匹配时：

- `on_no_match = 'cancel'`（默认）：退出搜索，光标不动。
- `on_no_match = 'jump'`：跳到上一段有效查询的首选结果。

首键或预填查询就无匹配时，两种配置都不跳转。

### 跳转行为

`jump.jumplist = true` 为 Search、Word、Line 和跨行的 Char 跳转记录起点。`jump.autojump` 默认关闭；在 Search、Word 或 Line 中开启后，实际候选恰好为一个时直接跳转，不受 `max_targets` 截断影响。

Search 的 `jump.pos` 支持 `'start'`（默认）、`'end'` 和 `'range'`（Visual 选区）。Word 和 Line 使用各自的目标列。`jump.offset` 按字符计数，限制在目标行内，范围选择忽略偏移。未设置偏移时，向后跳到 Search 匹配末尾会尝试右移一个字符。Search 的范围选择可用 `jump.inclusive` 临时覆盖 `'selection'`，离开 Visual 后恢复。

`jump.history`、`jump.register` 和 `jump.nohlsearch` 默认关闭。前两项保存查询的字面 Vim 模式，不会重放拼音匹配；`nohlsearch` 在跳转后清除 Neovim 原生搜索高亮。

## 使用方法

### 输入方案

| 方案      | 示例输入 → 文本                                                      |
| --------- | -------------------------------------------------------------------- |
| `english` | `config` → `config`                                                  |
| `pinyin`  | `zhongwen` → `中文`，`chongqing` → `重庆`，`apizhongwen` → `API中文` |
| `xiaohe`  | `vswf` → `中文`，`nihk` → `你好`，`isqk` → `重庆`                    |

拼音方案也接受字面输入。不输入声调，全拼用 `v` 代替 `ü`。如 `zhongw` 或 `vsw` 可部分匹配 `中文`。词典提供单字读音，不做上下文读音判断。

### 选择目标

- **Search**：输入查询后按标签，或按 `<CR>` 跳到首选匹配。能延续查询的键不会显示为标签。标签太少时按 `<Tab>` 锁定查询，为显示的匹配分配标签；未输入标签时按 `<BS>` 可返回继续输入。预览不会移动光标。
- **Word**：连续 ASCII 字母、数字和下划线组成单词，连续汉字组成独立的字段，并非词典分词。筛选时，Word 匹配每个字段，Line 匹配整行且每窗口每行最多一个目标。按 `<CR>` 确认筛选后再选标签。
- **Line**：即使关闭行号，标签也会显示在行号栏。会话结束后恢复原有 `'statuscolumn'`。

#### Char

Char 区分大小写，不使用拼音。

- `f` / `F`：向前或向后查找，落在匹配字符上。
- `t` / `T`：分别停在前向匹配的前一格、后向匹配的后一格。
- `char.jump_labels = true`：先跳，再给其他可见匹配加标签。`<CR>` 确认当前落点；带计数或录制、执行宏时不显示标签。
- 查找状态可见时，同组小写键或 `;` 沿首次方向继续，同组大写键或 `,` 反向。例如 `Fx` 向后查找后，`f` 继续向后，`F` 向前。
- 默认到头不循环。反向查找后，若检查到匹配跨过反向动作前的位置，则开启环绕。
- 跳转后保留可见匹配高亮和压暗。按 `<Esc>` 关闭显示，保留当前落点。

#### Tree-sitter

`treesitter_pick()` 立即选择最内层命名节点，并在节点边界显示行内标签。

- `;` / `,`：扩大或缩小选区，到达边界后循环。
- 标签：直接选择对应节点。
- `<CR>`：确认当前选区。
- `<Esc>`：恢复原光标位置或 Visual 选区。

`treesitter()` 不显示标签，直接选择或扩大选区。两者都需要当前缓冲区已有解析器。

`treesitter_search()` 复用 `search` 配置和输入方案，只查当前窗口的可见文本。按 `<Tab>` 冻结查询，为覆盖完整命中的最小命名节点分配标签；同一节点只标一次。`<CR>` 选择首个节点，`<Esc>` 保留光标和选区。成功返回目标，否则返回 `nil`，缺少解析器时同时返回原因。

Char 和 Tree-sitter 用于普通和 Visual 模式，不是操作符等待模式的动作。映射到 `n` 和 `x` 即可保留原生 `df`、`ct` 和点号重复。

## API

下列函数由 `require('jump')` 导出。

| 函数                                                                       | 返回值或约定                                                                                                                     |
| -------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| `setup(opts?)`                                                             | 设置默认配置。                                                                                                                   |
| `search(opts?)`、`word(opts?)`、`line(opts?)`、`jump({ mode = ..., ... })` | 成功时返回 `Jump.Target`；取消或无目标时返回 `nil`，已有活动会话时还会返回原因。`mode` 为 `search`、`word` 或 `line`。           |
| `char({ kind = key, ... })`                                                | 返回目标或 `nil`；不支持的编辑器模式或已有活动会话时，还会返回原因。`kind` 为 `f`、`F`、`t`、`T`、`;` 或 `,`。                   |
| `treesitter()`、`treesitter_pick(opts?)`                                   | 成功返回 `true`，否则返回 `false`，并在有原因时一并返回。                                                                        |
| `treesitter_search(opts?)` | 搜索当前窗口的可见文本并选择语法节点。 |
| `cancel()`                                                                 | 返回是否向活动会话发出了取消请求。                                                                                               |
| `register_input(name, provider)`                                           | 注册一个唯一名称。`codes(char, codepoint)` 返回非空编码字符串的列表（或 `{}` 表示仅字面匹配）；可选的 `query(text)` 规范化查询。 |
| `register_double_pinyin(name, scheme)`                                     | 注册声母、韵母和零声母映射，见[示例](#示例)。                                                                                    |

目标包含 `buf`、`win`、`row`、`col`、`type`，也可包含 `label` 和 `match`。行列从 0 开始，列以 UTF-8 字节计数。`match` 包含相对于整行的半开范围 `col`、`end_col`，以及 `kind`、`score` 和 `scheme`。另见[自定义匹配器](#自定义匹配器match)和 [LuaLS 类型](../lua/jump/types.lua)。

## 示例

### Char 和 Tree-sitter 映射

```lua
local jump = require('jump')
for _, key in ipairs({ 'f', 'F', 't', 'T', ';', ',' }) do
  vim.keymap.set({ 'n', 'x' }, key, function() jump.char({ kind = key }) end)
end
vim.keymap.set({ 'n', 'x' }, 'S', jump.treesitter_pick)
```

### 筛选行与排除窗口

```lua
local jump = require('jump')
jump.line({ query = 'zhongwen', position = 'first' })
jump.search({ exclude = { 'notify', 'neo-tree', function(win) return vim.wo[win].diff end } })
```

### 注册双拼方案

```lua
local jump = require('jump')
jump.register_double_pinyin('my_shuangpin', {
  initial = { zh = 'a' },
  final = { ong = 'b', en = 'c' },
  zero = { ai = 'dd' },
})
jump.setup({ input = { default = 'my_shuangpin' } })
```

此示例将 `abwc` 映射到 `中文`、`dd` 映射到 `爱`。定义完整方案时，提供声母和韵母映射（每项一个小写 ASCII 字母或 `;`），以及零声母映射（每个音节两个键）。未列出的单字母声母沿用本身，缺少完整映射的音节会被跳过。自定义方案复用内置词典，并保留字面匹配。

## 高亮

| 选项                  | 默认高亮组                                 | 用途                                     |
| --------------------- | ------------------------------------------ | ---------------------------------------- |
| `highlights.match`    | `Search`                                   | 匹配文本。                               |
| `highlights.label`    | `IncSearch`；Search 使用 `JumpSearchLabel` | 目标标签。                               |
| `highlights.preview`  | `Visual`；Search 使用 `IncSearch`          | 首选候选。                               |
| `highlights.backdrop` | `JumpBackdrop`                             | 周围文字，默认在 Search、Word 和 Char 中开启。 |

`JumpSearchLabel` 默认使用粉色背景和深色粗体。`JumpBackdrop` 将 `Comment` 的前景色向背景色混合 25%。可用 `vim.api.nvim_set_hl()` 定义高亮组，或在 `highlights` 中修改组名。Tree-sitter 范围使用 Neovim 的 Visual 选区显示。

找不到目标时，检查可见行、窗口范围、查找方向和候选数限制。使用拼音时，可输入原文以排除词典缺少读音的情况。如果提示缺少拼音数据，确认加入 `runtimepath` 的是完整的插件目录。

手动安装后如果找不到 `:help jump.nvim-zh`，请执行 `:helptags ALL`。
