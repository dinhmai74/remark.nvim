if vim.g.loaded_remark then
  return
end
vim.g.loaded_remark = true

if vim.fn.has("nvim-0.12") == 0 then
  vim.notify("remark.nvim needs Neovim >= 0.12", vim.log.levels.ERROR)
  return
end

vim.api.nvim_set_hl(0, "RemarkSign", { link = "DiagnosticInfo", default = true })
vim.api.nvim_set_hl(0, "RemarkText", { link = "DiagnosticVirtualTextInfo", default = true })

local function command(name, fn, opts)
  vim.api.nvim_create_user_command(
    name,
    fn,
    vim.tbl_extend("force", { desc = "remark" }, opts or {})
  )
end

command("RemarkStart", function(args)
  require("remark").start({ force = args.bang })
end, { bang = true })

command("RemarkClear", function(args)
  require("remark").clear({ force = args.bang })
end, { bang = true })

command("RemarkComment", function(args)
  if args.bang then
    return require("remark").comment({ file = true })
  end
  local line1, line2 = args.line1, args.line2
  -- <cmd> mappings in visual mode don't pass a range, so read the selection directly
  if args.range == 0 and vim.fn.mode():match("^[vV\22]") then
    line1, line2 = vim.fn.line("v"), vim.fn.line(".")
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "nx", false)
  end
  require("remark").comment({ line1 = line1, line2 = line2 })
end, { range = true, bang = true })

command("RemarkComments", function()
  require("remark").list()
end)

command("RemarkEdit", function()
  require("remark").edit()
end)

command("RemarkDelete", function()
  require("remark").delete()
end)

command("RemarkDone", function()
  require("remark").done()
end)

command("RemarkView", function()
  require("remark").view()
end)

command("RemarkExport", function(args)
  require("remark").export(args.fargs[1])
end, {
  nargs = "?",
  complete = function()
    return require("remark.exporters").names()
  end,
})
