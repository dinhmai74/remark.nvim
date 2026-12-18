local store = require("remark.store")

local M = {}

local current = nil
-- the project and where its review is saved, set on first use so a later :cd keeps the same review
local root = nil
local file = nil
local loaded = false

-- what goes to disk, the rest (bufnr, marks) only means something in this instance
local SAVED = { "id", "path", "start_line", "end_line", "text", "created_at", "lines_deleted" }

local function new_id()
  return string.format("%s-%04x", os.date("%Y%m%d-%H%M%S"), math.random(0, 0xffff))
end

local function load()
  if loaded then
    return
  end
  loaded = true
  if not require("remark.config").options.persist then
    return
  end
  root = store.root()
  file = store.file(root)
  local saved, err = store.read(file)
  if err then
    -- don't save over a review we couldn't read
    file = nil
    return require("remark.ui").notify(err .. ", not saving remarks", vim.log.levels.ERROR)
  end
  if saved and #saved.comments > 0 then
    current = saved
    require("remark.locations").restore(current.comments)
    require("remark.ui").notify(
      string.format("restored %d remark(s) from last time", #current.comments)
    )
  end
end

-- the lines each remark was on, so it can find them again if the file changes before
-- the next load. stale ones keep the lines they were made on
local function saved_comment(c)
  local locations = require("remark.locations")
  locations.refresh(c)
  if c.bufnr and not (c.lines_deleted or c.stale) then
    c.lines = locations.read_lines(c)
  end
  local out = { lines = c.lines, stale = c.stale }
  for _, key in ipairs(SAVED) do
    out[key] = c[key]
  end
  return out
end

function M.save()
  if not file then
    return
  end
  if not current or #current.comments == 0 then
    return store.remove(file)
  end
  store.write(file, {
    id = current.id,
    created_at = current.created_at,
    branch = current.branch,
    next_id = current.next_id,
    comments = vim.tbl_map(saved_comment, current.comments),
  })
end

function M.start()
  load()
  current = {
    id = new_id(),
    created_at = os.time(),
    -- only saved reviews ask about branches
    branch = root and store.branch(root),
    comments = {},
    next_id = 1,
  }
  return current
end

function M.clear()
  load()
  current = nil
end

function M.current()
  load()
  return current
end

-- the branch you're on when the review has remarks from another one
function M.other_branch()
  load()
  if not (root and current and current.branch and #current.comments > 0) then
    return nil
  end
  local branch = store.branch(root)
  if branch and branch ~= current.branch then
    return branch
  end
end

-- starts a session if there isn't one
-- second return is true when a new one was started
function M.ensure()
  load()
  if current then
    return current, false
  end
  return M.start(), true
end

function M.add(fields)
  local s = M.ensure()
  local comment = {
    id = s.next_id,
    path = fields.path,
    start_line = fields.start_line,
    end_line = fields.end_line or fields.start_line,
    text = fields.text,
    created_at = os.time(),
  }
  s.next_id = s.next_id + 1
  table.insert(s.comments, comment)
  return comment
end

function M.get(id)
  for _, c in ipairs(M.all()) do
    if c.id == id then
      return c
    end
  end
end

function M.update(id, text)
  local c = M.get(id)
  if c then
    c.text = text
  end
  return c
end

function M.remove(id)
  for i, c in ipairs(M.all()) do
    if c.id == id then
      return table.remove(current.comments, i)
    end
  end
end

function M.all()
  load()
  return current and current.comments or {}
end

-- the comments already loaded, for autocmds that shouldn't read the saved review
function M.loaded()
  return current and current.comments or {}
end

return M
