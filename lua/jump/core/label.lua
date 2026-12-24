local M = {}

function M.validate(alphabet)
  if
    type(alphabet) ~= "string"
    or #alphabet < 2
    or not alphabet:match("^[a-zA-Z0-9]+$")
  then
    error("invalid label alphabet", 2)
  end

  local seen = {}

  for key in alphabet:gmatch(".") do
    if seen[key] then
      error("duplicate label key: " .. key, 2)
    end
    seen[key] = true
  end
end

---@param targets Jump.Target[]
---@param alphabet string
function M.assign(targets, alphabet)
  if #targets == 0 then
    return
  end

  local queue = {}

  for key in alphabet:gmatch(".") do
    queue[#queue + 1] = key
  end

  while #queue < #targets do
    local index = #queue

    while #queue[index] > #queue[1] do
      index = index - 1
    end

    local prefix = table.remove(queue, index)

    for key in alphabet:gmatch(".") do
      queue[#queue + 1] = prefix .. key
    end
  end

  for i, target in ipairs(targets) do
    target.label = queue[i]
  end
end

return M
