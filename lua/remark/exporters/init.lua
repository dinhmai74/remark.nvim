local M = {}

-- an exporter is fn(review), review = { id, created_at, comments }
local registry = {
  clipboard = function(review)
    return require("remark.exporters.text").copy(review)
  end,
  buffer = function(review)
    return require("remark.exporters.text").open(review)
  end,
  quickfix = function(review)
    return require("remark.exporters.quickfix").export(review)
  end,
  loclist = function(review)
    return require("remark.exporters.quickfix").loclist(review)
  end,
  github = function(review)
    return require("remark.exporters.github").export(review)
  end,
  gitlab = function(review)
    return require("remark.exporters.gitlab").export(review)
  end,
}

function M.register(name, fn)
  if type(name) ~= "string" or name == "" then
    error("remark: exporter name must be a non-empty string", 2)
  end
  if type(fn) ~= "function" then
    error("remark: exporter must be a function", 2)
  end
  registry[name] = fn
end

function M.get(name)
  return registry[name]
end

function M.names()
  local names = vim.tbl_keys(registry)
  table.sort(names)
  return names
end

return M
