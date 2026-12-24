local collect = require("jump.core.collect")

local function row_can_extend(view, row, text, match, direction)
  if view.skip[row] then
    return false
  end

  for _, result in ipairs(match(text)) do
    if collect.in_direction(view, row, result.col, direction) then
      return true
    end
  end

  return false
end

local function can_extend(views, opts, query)
  local match = collect.matcher(opts, query)

  for _, view in ipairs(views) do
    for i, text in ipairs(view.lines) do
      if
        row_can_extend(view, view.first + i - 1, text, match, opts.direction)
      then
        return true
      end
    end
  end

  return false
end

local function target_id(target)
  return table.concat({ target.win, target.buf, target.row, target.col }, ":")
end

---@param targets Jump.Target[]
---@param views Jump.View[]
---@param opts Jump.ResolvedConfig
---@param query string
---@param previous table<string, string>
---@return table<string, string>
return function(targets, views, opts, query, previous)
  local safe, available, assigned = {}, {}, {}

  for key in opts.labels:gmatch(".") do
    if
      #query >= opts.max_query_bytes
      or not can_extend(views, opts, query .. key)
    then
      safe[#safe + 1], available[key] = key, true
    end
  end

  for _, target in ipairs(targets) do
    local key = previous[target_id(target)]

    if key and available[key] then
      target.label, available[key] = key, nil
    end
  end

  local index = 1

  for _, target in ipairs(targets) do
    if not target.label then
      while safe[index] and not available[safe[index]] do
        index = index + 1
      end
      target.label = safe[index]
    end

    index = index + 1
    assigned[target_id(target)] = target.label
  end

  return assigned
end
