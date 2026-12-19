local M = {}

function M.setup(opts)
  require("remark.config").setup(opts)
end

-- opts: { force = true } starts without asking
function M.start(opts)
  require("remark.ui").start(opts)
end

-- opts: { force = true } clears without asking
function M.clear(opts)
  require("remark.ui").clear(opts)
end

-- opts: { line1, line2 } for lines, or { file = true } for the whole file
function M.comment(opts)
  require("remark.ui").comment(opts or {})
end

function M.list()
  require("remark.ui").list()
end

function M.edit()
  require("remark.ui").edit()
end

function M.delete()
  require("remark.ui").delete()
end

function M.export(name)
  local ui = require("remark.ui")
  local exporters = require("remark.exporters")
  name = name or "clipboard"
  local exporter = exporters.get(name)
  if not exporter then
    local available = table.concat(exporters.names(), ", ")
    return ui.notify(
      string.format("unknown exporter '%s', available: %s", name, available),
      vim.log.levels.ERROR
    )
  end
  local review = ui.review()
  if #review.comments == 0 then
    return ui.notify("no remarks yet", vim.log.levels.WARN)
  end
  local ok, err = pcall(exporter, review)
  if not ok then
    ui.notify(string.format("%s export failed: %s", name, err), vim.log.levels.ERROR)
  end
end

function M.done()
  M.export("clipboard")
end

function M.view()
  M.export("buffer")
end

function M.register_exporter(name, fn)
  require("remark.exporters").register(name, fn)
end

return M
