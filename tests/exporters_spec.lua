local h = require("tests.helpers")
local test, eq = h.test, h.eq

local function one_comment()
  h.answer("a remark")
  h.edit("a.lua", { "1", "2" })
  h.cmd("2RemarkComment")
end

test("built in exporters are registered by default", function()
  h.reset()
  eq(
    require("remark.exporters").names(),
    { "buffer", "clipboard", "github", "gitlab", "loclist", "quickfix" }
  )
end)

test("register validates its args", function()
  h.reset()
  local exporters = require("remark.exporters")
  assert(not pcall(exporters.register, "", function() end))
  assert(not pcall(exporters.register, "x", "nope"))
end)

test("custom exporter gets a plain review", function()
  h.reset()
  local got
  require("remark").register_exporter("mine", function(review)
    got = review
  end)
  one_comment()
  vim.cmd("RemarkExport mine")
  local session = require("remark.session").current()
  eq(got.id, session.id)
  eq(got.created_at, session.created_at)
  local c = got.comments[1]
  eq(
    { c.id, c.path, c.start_line, c.end_line, c.text, c.code },
    { 1, "a.lua", 2, 2, "a remark", { "2" } }
  )
  eq(c.bufnr, nil)
  eq(c.mark, nil)
  eq(
    require("remark.exporters").names(),
    { "buffer", "clipboard", "github", "gitlab", "loclist", "mine", "quickfix" }
  )
end)

test("unknown exporter", function()
  h.reset()
  one_comment()
  vim.cmd("RemarkExport unknown")
  eq(
    h.notes[#h.notes].msg,
    "remark: unknown exporter 'unknown', available: buffer, clipboard, github, gitlab, loclist, "
      .. "quickfix"
  )
  eq(h.notes[#h.notes].level, vim.log.levels.ERROR)
end)

test("failing exporter is reported", function()
  h.reset()
  require("remark").register_exporter("boom", function()
    error("nope", 0)
  end)
  one_comment()
  vim.cmd("RemarkExport boom")
  eq(h.notes[#h.notes].msg, "remark: boom export failed: nope")
end)

test("export defaults to the clipboard", function()
  h.reset()
  one_comment()
  vim.cmd("RemarkExport")
  eq(vim.list_slice(h.clipboard, 1, 2), { "Review Comments", "===============" })
end)

test("falls back to the unnamed register w/o a clipboard", function()
  h.reset()
  one_comment()
  local has = vim.fn.has
  vim.fn.has = function(feature)
    return feature == "clipboard" and 0 or has(feature)
  end
  vim.cmd("RemarkExport")
  vim.fn.has = has
  eq(h.clipboard, {})
  eq(vim.split(vim.fn.getreg('"'), "\n")[1], "Review Comments")
  eq(h.notes[#h.notes].level, vim.log.levels.WARN)
end)

test("nothing to export", function()
  h.reset()
  vim.cmd("RemarkExport")
  eq(h.notes[#h.notes].msg, "remark: no remarks yet")
end)

h.done()
