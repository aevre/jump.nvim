local root = ... or "."
local check = dofile(root .. "/tests/check.lua")
package.path = root
  .. "/lua/?.lua;"
  .. root
  .. "/lua/?/init.lua;"
  .. package.path
vim.opt.runtimepath:prepend(root)
local input = require("jump.input")
local config = require("jump.config")
config.setup({ input = { default = "pinyin" } })
local function eq(a, b, name)
  check(
    vim.deep_equal(a, b),
    (name or "not equal")
      .. "\nwant: "
      .. vim.inspect(b)
      .. "\n got: "
      .. vim.inspect(a)
  )
end
local p = input.get("pinyin")

-- Pinyin normalization and lazy scheme loading.
eq(
  p.codes("中", 0x4E2D),
  { "zhong" },
  "tone variants deduplicate on first lookup"
)
eq(
  p.codes("中", 0x4E2D),
  { "zhong" },
  "cached lookup preserves normalized readings"
)
check(
  vim.tbl_contains(p.codes("绿", 0x7EFF), "lv"),
  "tone normalization preserves umlaut as v"
)
check(vim.tbl_contains(p.codes("重", 0x91CD), "chong"), "polyphone")
check(
  not package.loaded["jump.input.schemes.xiaohe"],
  "full pinyin does not load Xiaohe"
)

-- Built-in Xiaohe and its legacy alias.
local xiaohe = input.get("xiaohe")
check(xiaohe == input.get("double_pinyin"), "legacy scheme name aliases Xiaohe")
eq(xiaohe.codes("中", 0x4E2D), { "vs" }, "xiaohe zhong")
eq(xiaohe.codes("好", 0x597D), { "hk" }, "xiaohe hao")
check(
  vim.tbl_contains(xiaohe.codes("昂", 0x6602), "ah"),
  "xiaohe zero initial"
)
local xiaohe_match = require("jump.core.matcher").compile(
  config.get("search", { input = { default = "xiaohe" } }),
  "isqk"
)
check(xiaohe_match("重庆")[1].kind == "exact", "Xiaohe polyphonic match")

-- Custom double-pinyin registration.
local jump = require("jump")
local scheme = {
  initial = { zh = "a" },
  final = { ong = "b", en = "c" },
  zero = { ai = "dd" },
}
jump.register_double_pinyin("custom", scheme)
scheme.final.ong = "z"
eq(
  input.get("custom").codes("中", 0x4E2D),
  { "ab" },
  "custom scheme owns its configuration"
)
check(
  vim.tbl_contains(input.get("custom").codes("爱", 0x7231), "dd"),
  "custom zero initial"
)
check(
  not pcall(jump.register_double_pinyin, "double_pinyin", scheme),
  "built-in names are reserved"
)
check(
  not pcall(
    jump.register_double_pinyin,
    "bad",
    { final = { ong = "too-long" } }
  ),
  "reject invalid key"
)
local custom = require("jump.core.matcher").compile(
  config.get("search", { input = { default = "custom" } }),
  "apiabwc"
)
check(
  custom("API中文")[1].kind == "exact",
  "custom scheme composes with literal matching"
)

-- UTF-8 match ranges and the literal English provider.
local opts = config.get("search", { input = { default = "pinyin" } })
local matcher = require("jump.core.matcher").compile(opts, "zhongwen")
local result = matcher("中文")
check(
  #result == 1 and result[1].col == 0 and result[1].end_col == #"中文",
  "unicode match range"
)
local english = require("jump.core.matcher").compile(
  config.get("search", { input = { default = "english" } }),
  "api"
)
check(english("API client")[1].col == 0, "english match")
print("jump.nvim core tests: ok")
