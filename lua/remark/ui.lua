local session = require("remark.session")
local locations = require("remark.locations")

local M = {}

local function notify(msg, level)
  vim.notify("remark: " .. msg, level or vim.log.levels.INFO)
end
M.notify = notify

-- false when there's no clipboard and it went to the unnamed register instead
function M.copy(text)
  if vim.fn.has("clipboard") == 1 then
    vim.fn.setreg("+", text)
    return true
  end
  vim.fn.setreg('"', text)
  return false
end

local function ask(loc, default, save)
  local label = locations.label(loc, true)
  require("remark.float").open({
    title = "Remark " .. label,
    name = "remark://" .. label,
    text = default,
    on_save = save,
    -- file remarks have no lines to sit by, nor do remarks on another buffer
    lines = loc.start_line and not loc.lines_deleted and loc.path == locations.path(0) and {
      loc.start_line,
      loc.end_line,
    } or nil,
  })
end

local function update(c, text)
  locations.draw(session.update(c.id, text))
  session.save()
end

local function edit_text(c)
  ask(c, c.text, function(text)
    update(c, text)
  end)
end

-- a remark on exactly these lines (or the file), only overlapping ones don't count
local function same_location(loc)
  for _, c in ipairs(M.comments()) do
    if
      c.path == loc.path
      and c.start_line == loc.start_line
      and c.end_line == loc.end_line
      and not c.lines_deleted
    then
      return c
    end
  end
end

local function discard_all()
  for _, c in ipairs(session.all()) do
    locations.detach(c)
  end
  session.clear()
  session.save()
end

local function add_comment(loc, bufnr)
  local existing = same_location(loc)
  if existing then
    return edit_text(existing)
  end

  local created
  ask(loc, nil, function(text)
    if created then
      return update(created, text)
    end
    local _, started = session.ensure()
    if started then
      notify("started a new review")
    end
    loc.text = text
    created = session.add(loc)
    locations.attach(created, bufnr)
    session.save()
  end)
end

function M.comment(opts)
  local bufnr = vim.api.nvim_get_current_buf()
  local loc, err
  if opts.file then
    loc, err = locations.capture(bufnr)
  else
    loc, err = locations.capture(bufnr, opts.line1, opts.line2)
  end
  if not loc then
    return notify("can't comment here, " .. err, vim.log.levels.WARN)
  end

  local branch = session.other_branch()
  if not branch then
    return add_comment(loc, bufnr)
  end
  local s = session.current()
  vim.ui.select({ "Yes", "No" }, {
    prompt = string.format(
      "On %s now, discard %d remark(s) from %s and start a new review?",
      branch,
      #s.comments,
      s.branch
    ),
  }, function(choice)
    -- cancelling comments nowhere, so it asks again next time
    if choice == "Yes" then
      discard_all()
      session.start()
      notify("started a new review")
    elseif choice == "No" then
      s.branch = branch
      session.save()
    else
      return
    end
    add_comment(loc, bufnr)
  end)
end

-- runs fn straight away when there's nothing to lose or opts.force is set, otherwise asks first
local function confirm_discard(question, opts, fn)
  local count = #session.all()
  if count == 0 or (opts and opts.force) then
    return fn()
  end
  vim.ui.select({ "Yes", "No" }, {
    prompt = string.format("Discard %d remark(s) and %s?", count, question),
  }, function(choice)
    if choice == "Yes" then
      fn()
    end
  end)
end

-- opts: { force = true } starts without asking
function M.start(opts)
  confirm_discard("start a new review", opts, function()
    discard_all()
    session.start()
    notify("started a new review")
  end)
end

-- opts: { force = true } clears without asking
function M.clear(opts)
  if #session.all() == 0 then
    return notify("no remarks to clear")
  end
  confirm_discard("clear the review", opts, function()
    discard_all()
    notify("cleared remarks")
  end)
end

function M.comments()
  local comments = session.all()
  for _, c in ipairs(comments) do
    locations.refresh(c)
  end
  return comments
end

-- the lines a remark was on are gone, so it's exported as a file remark w/ this note
local function deleted_note(c)
  if c.start_line == c.end_line then
    return string.format("Line %d was deleted.", c.start_line)
  end
  return string.format("Lines %d-%d were deleted.", c.start_line, c.end_line)
end

-- the file changed while neovim was closed and the lines weren't found again
local function stale_note(c)
  if c.start_line == c.end_line then
    return string.format("Line %d changed since this remark was made.", c.start_line)
  end
  return string.format("Lines %d-%d changed since this remark was made.", c.start_line, c.end_line)
end

-- plain copy of the session for exporters, w/o bufnr/mark internals
function M.review()
  local s = session.current()
  local comments = {}
  for _, c in ipairs(M.comments()) do
    local deleted = c.lines_deleted
    table.insert(comments, {
      id = c.id,
      path = locations.display(c.path),
      start_line = not deleted and c.start_line or nil,
      end_line = not deleted and c.end_line or nil,
      text = deleted and (deleted_note(c) .. "\n" .. c.text)
        or c.stale and (stale_note(c) .. "\n" .. c.text)
        or c.text,
      code = not deleted and locations.read_lines(c) or nil,
      created_at = c.created_at,
    })
  end
  return { id = s and s.id, created_at = s and s.created_at, comments = comments }
end

local function format_item(c)
  return locations.label(c) .. "  " .. vim.split(c.text, "\n", { plain = true })[1]
end

local function at_cursor(comments)
  local path = locations.path(0)
  local line = vim.fn.line(".")
  return vim.tbl_filter(function(c)
    return c.path == path
      and c.start_line ~= nil
      and not c.lines_deleted
      and c.start_line <= line
      and line <= c.end_line
  end, comments)
end

-- w/ prefer_cursor, a single comment under the cursor is used directly
-- and several are narrowed down to those
local function pick(prompt, cb, prefer_cursor)
  local comments = M.comments()
  if #comments == 0 then
    return notify("no remarks yet", vim.log.levels.WARN)
  end
  if prefer_cursor then
    local here = at_cursor(comments)
    if #here == 1 then
      return cb(here[1])
    elseif #here > 1 then
      comments = here
    end
  end
  vim.ui.select(comments, { prompt = prompt, format_item = format_item }, function(c)
    if c then
      cb(c)
    end
  end)
end

function M.jump(c)
  if c.bufnr and vim.api.nvim_buf_is_valid(c.bufnr) then
    vim.api.nvim_set_current_buf(c.bufnr)
  else
    vim.cmd.edit(vim.fn.fnameescape(locations.display(c.path)))
  end
  if c.start_line and not c.lines_deleted then
    local line = math.min(c.start_line, vim.api.nvim_buf_line_count(0))
    vim.api.nvim_win_set_cursor(0, { line, 0 })
  end
end

function M.list()
  pick("Remarks", M.jump)
end

function M.edit()
  pick("Edit remark", edit_text, true)
end

function M.delete()
  pick("Delete remark", function(c)
    locations.detach(c)
    session.remove(c.id)
    session.save()
    notify("deleted remark on " .. locations.label(c))
  end, true)
end

return M
