local M = {}

local builtins = {
  xiaohe = "jump.input.schemes.xiaohe",
  double_pinyin = "jump.input.schemes.xiaohe",
}

local raw_readings ---@type table<integer, string>?
local dictionary = {} ---@type table<integer, string[]>
local providers = {} ---@type table<string, Jump.InputProvider>

local accents = {
  a = "āáǎà",
  e = "ēéěèêếề",
  i = "īíǐì",
  o = "ōóǒò",
  u = "ūúǔù",
  v = "üǖǘǚǜ",
  n = "ńňǹ",
  m = "ḿ",
}

local normalize = {}

for base, letters in pairs(accents) do
  for index = 0, vim.fn.strchars(letters) - 1 do
    normalize[vim.fn.strcharpart(letters, index, 1)] = base
  end
end

local function strip_tone(value)
  return (value:gsub("[\194-\244][\128-\191]*", normalize))
end

local function readings(cp)
  if dictionary[cp] then
    return dictionary[cp]
  end

  if not raw_readings then
    local path = vim.api.nvim_get_runtime_file("data/jump-pinyin.txt", false)[1]

    if not path then
      error("jump.nvim: missing bundled pinyin data")
    end

    local file, open_err = io.open(path, "rb")
    if not file then
      error(open_err)
    end
    local data, read_err = file:read("*a")
    file:close()
    if not data then
      error(read_err)
    end
    raw_readings = {}

    for hex, values in ("\n" .. data):gmatch("\nU%+(%x+):[ \t]*([^#\r\n]+)") do
      raw_readings[tonumber(hex, 16)] = values
    end
  end

  -- Normalize only characters reached by a query, not the entire dictionary at startup.
  local list, seen = {}, {}

  for raw in (raw_readings[cp] or ""):gmatch("[^,]+") do
    local value = strip_tone(raw):gsub("%s+", "")

    if value:match("^[a-z]+$") and not seen[value] then
      list[#list + 1], seen[value] = value, true
    end
  end

  dictionary[cp] = list
  raw_readings[cp] = nil

  return list
end

function M.is_han(cp)
  return cp == 0x3007
    or (cp >= 0x3400 and cp <= 0x4DBF)
    or (cp >= 0x4E00 and cp <= 0x9FFF)
    or (cp >= 0xF900 and cp <= 0xFAFF)
    or (cp >= 0x20000 and cp <= 0x2FA1F)
    or (cp >= 0x30000 and cp <= 0x3347F)
end

providers.english = {
  codes = function()
    return {}
  end,
}

providers.pinyin = {
  codes = function(_, cp)
    return M.is_han(cp) and readings(cp) or {}
  end,
}

function M.get(name)
  local module = builtins[name]

  if module and not providers.xiaohe then
    providers.xiaohe = require("jump.input.double_pinyin").provider(
      require(module),
      providers.pinyin.codes
    )
  end

  local provider = providers[module and "xiaohe" or name]
  if not provider then
    error("jump.nvim: unknown input scheme: " .. tostring(name), 2)
  end
  return provider
end

function M.register(name, provider)
  if
    type(name) ~= "string"
    or name == ""
    or providers[name]
    or builtins[name]
  then
    error("invalid or duplicate input scheme", 2)
  end
  if
    type(provider) ~= "table"
    or type(provider.codes) ~= "function"
    or (provider.query ~= nil and type(provider.query) ~= "function")
  then
    error("invalid input provider", 2)
  end

  providers[name] = vim.deepcopy(provider)
end

function M.fold(text, sensitive)
  if sensitive then
    return text
  end

  if text:find("[\128-\255]") then
    return vim.fn.tolower(text)
  end

  return text:lower()
end

return M
