local h = require("tests.helpers")
local test, eq = h.test, h.eq

-- persist is off by default, setup runs again after each restart like a user's config
local function reset()
  h.reset()
  require("remark").setup({ persist = true })
end

local function quit()
  h.quit()
  require("remark").setup({ persist = true })
end

local function remarks()
  return vim.tbl_map(function(c)
    return { c.text, c.start_line, c.end_line }
  end, require("remark.ui").comments())
end

local function saved_files()
  return vim.fn.glob(vim.fs.joinpath(vim.fn.stdpath("data"), "remark", "*"), false, true)
end

-- a remark on lines 2-3 of a.lua, then quit
local function review()
  reset()
  h.answer("check this")
  h.edit("a.lua", { "one", "two", "three", "four" })
  h.cmd("2,3RemarkComment")
  quit()
end

test("remarks are still there after quitting", function()
  review()
  eq(remarks(), { { "check this", 2, 3 } })
  eq(h.notes[1].msg, "remark: restored 1 remark(s) from last time")
end)

test("the saved review is only read when it's used", function()
  review()
  h.edit("a.lua", { "one", "two", "three", "four" })
  eq(require("remark.session").loaded(), {})
  eq(h.notes, {})
end)

test("restored remarks attach to open buffers and new ones", function()
  review()
  local bufnr = h.edit("a.lua", { "one", "two", "three", "four" })
  require("remark.session").all()
  local marks = vim.api.nvim_buf_get_extmarks(bufnr, require("remark.locations").ns, 0, -1, {})
  assert(#marks > 0, "no extmarks on the open buffer")
  vim.cmd("1")
  vim.api.nvim_buf_set_lines(bufnr, 0, 0, false, { "zero" })
  eq(remarks(), { { "check this", 3, 4 } })
end)

test("ids carry on after a restore", function()
  review()
  h.answer("second")
  h.edit("a.lua", { "one", "two", "three", "four" })
  h.cmd("4RemarkComment")
  eq(
    vim.tbl_map(function(c)
      return c.id
    end, require("remark.session").all()),
    { 1, 2 }
  )
end)

test("follows lines that moved while neovim was closed", function()
  review()
  h.write("a.lua", { "new", "lines", "one", "two", "three", "four" })
  eq(remarks(), { { "check this", 4, 5 } })
  eq(require("remark.ui").review().comments[1].text, "check this")
end)

test("unsaved edits don't move the saved lines", function()
  reset()
  h.answer("check this")
  local bufnr = h.edit("a.lua", { "one", "two", "three", "four" })
  h.cmd("2RemarkComment")
  vim.api.nvim_buf_set_lines(bufnr, 0, 0, false, { "never", "saved" })
  vim.bo[bufnr].modified = false
  quit()
  eq(remarks(), { { "check this", 2, 2 } })
end)

test("changed lines are kept but noted", function()
  review()
  h.write("a.lua", { "one", "2", "3", "four" })
  eq(remarks(), { { "check this", 2, 3 } })
  local text = require("remark.ui").review().comments[1].text
  eq(text, "Lines 2-3 changed since this remark was made.\ncheck this")
  -- stays noted after another restart
  quit()
  eq(require("remark.ui").review().comments[1].text, text)
end)

test("file remarks and deleted files restore", function()
  reset()
  h.answer("whole file", "line")
  h.edit("a.lua", { "one" })
  h.cmd("RemarkComment!")
  h.cmd("RemarkComment")
  quit()
  os.remove("a.lua")
  eq(remarks(), { { "whole file" }, { "line", 1, 1 } })
end)

test("clear and start delete the saved review", function()
  review()
  h.pick(1)
  vim.cmd("RemarkClear")
  eq(saved_files(), {})
  quit()
  eq(remarks(), {})

  review()
  h.pick(1)
  vim.cmd("RemarkStart")
  eq(saved_files(), {})
end)

test("clear! and start! delete the saved review", function()
  review()
  vim.cmd("RemarkClear!")
  eq(saved_files(), {})

  review()
  vim.cmd("RemarkStart!")
  eq(saved_files(), {})
end)

test("deleting the last remark deletes the saved review", function()
  review()
  h.edit("a.lua", { "one", "two", "three", "four" })
  vim.cmd("2")
  vim.cmd("RemarkDelete")
  eq(saved_files(), {})
end)

test("a subfolder of the repo finds the same review", function()
  reset()
  vim.fn.mkdir(".git", "p")
  vim.fn.mkdir("sub", "p")
  h.answer("root")
  h.edit("a.lua", { "one" })
  h.cmd("RemarkComment")
  quit()
  vim.cmd.cd("sub")
  eq(remarks(), { { "root", 1, 1 } })
end)

test("other projects have their own review", function()
  review()
  local dir = vim.fn.tempname()
  vim.fn.mkdir(dir, "p")
  vim.cmd.cd(dir)
  eq(remarks(), {})
end)

test("nothing is saved by default", function()
  h.reset()
  h.answer("x")
  h.edit("a.lua", { "one" })
  h.cmd("RemarkComment")
  quit()
  eq(saved_files(), {})
end)

test("an unreadable saved review isn't overwritten", function()
  review()
  local file = saved_files()[1]
  vim.fn.writefile({ "not json" }, file)
  h.answer("new")
  h.edit("a.lua", { "one" })
  h.cmd("RemarkComment")
  eq(h.notes[1].level, vim.log.levels.ERROR)
  quit()
  eq(vim.fn.readfile(file), { "not json" })
end)

local function git(...)
  local result = vim.system({ "git", ... }):wait()
  assert(result.code == 0, result.stderr)
end

local A = { "one", "two", "three" }

-- a remark on line 1 of a.lua on main, then quit and switch to another branch
local function branch_review()
  reset()
  git("init", "-q", "-b", "main")
  h.answer("on main")
  h.edit("a.lua", A)
  h.cmd("1RemarkComment")
  quit()
  git("checkout", "-q", "-b", "other")
end

test("commenting on another branch asks to start a new review", function()
  branch_review()
  h.pick(1)
  h.answer("on other")
  h.edit("a.lua", A)
  h.cmd("2RemarkComment")
  eq(
    h.last_select.opts.prompt,
    "On other now, discard 1 remark(s) from main and start a new review?"
  )
  eq(remarks(), { { "on other", 2, 2 } })
  quit()
  eq(remarks(), { { "on other", 2, 2 } })
end)

test("answering no keeps the review and asks once per branch", function()
  branch_review()
  h.pick(2)
  h.answer("on other")
  h.edit("a.lua", A)
  h.cmd("2RemarkComment")
  eq(remarks(), { { "on main", 1, 1 }, { "on other", 2, 2 } })
  quit()
  h.pick()
  h.answer("again")
  h.edit("a.lua", A)
  h.cmd("3RemarkComment")
  eq(h.last_select, nil)
  eq(#remarks(), 3)
end)

test("cancelling the question adds nothing and asks again", function()
  branch_review()
  h.pick()
  h.edit("a.lua", A)
  vim.cmd("2RemarkComment")
  eq(h.float_open(), false)
  eq(remarks(), { { "on main", 1, 1 } })
  h.last_select = nil
  vim.cmd("2RemarkComment")
  assert(h.last_select, "didn't ask again")
end)

test("listing and exporting on another branch never ask", function()
  branch_review()
  h.pick()
  eq(remarks(), { { "on main", 1, 1 } })
  require("remark.ui").review()
  eq(h.last_select, nil)
end)

test("a detached HEAD never asks", function()
  reset()
  git("init", "-q", "-b", "main")
  git("-c", "user.name=t", "-c", "user.email=t", "commit", "-q", "--allow-empty", "-m", "x")
  h.answer("on main")
  h.edit("a.lua", A)
  h.cmd("1RemarkComment")
  quit()
  git("checkout", "-q", "--detach")
  h.pick()
  h.answer("detached")
  h.edit("a.lua", A)
  h.cmd("2RemarkComment")
  eq(h.last_select, nil)
  eq(remarks(), { { "on main", 1, 1 }, { "detached", 2, 2 } })
end)

h.done()
