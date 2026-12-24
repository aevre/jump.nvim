return function(condition, message)
  if not condition then
    error(message or "test condition failed", 2)
  end
end
