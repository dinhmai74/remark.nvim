local M = {}

M.ns = vim.api.nvim_create_namespace("remark")

-- absolute, so remarks still point at the right file after a :cd
function M.path(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr)
  if name == "" then
    return nil
  end
  return name
end

-- non-file buffers like diffview:// or fugitive://
function M.is_uri(path)
  return path:match("^%a[%w+.-]*://") ~= nil
end

-- relative to the current cwd for showing and exporting
-- non-file buffers keep their full name
function M.display(path)
  if M.is_uri(path) then
    return path
  end
  return vim.fn.fnamemodify(path, ":.")
end

function M.capture(bufnr, line1, line2)
  local path = M.path(bufnr)
  if not path then
    return nil, "buffer has no name"
  end
  -- diff views, scratch buffers etc. don't map to real file lines, so the remark would drift
  if vim.bo[bufnr].buftype ~= "" then
    return nil, "not a file buffer, jump to the source line first"
  end
  if not line1 then
    return { path = path }
  end
  line2 = line2 or line1
  if line1 > line2 then
    line1, line2 = line2, line1
  end
  return { path = path, start_line = line1, end_line = line2 }
end

-- short drops the directories, for prompts where the full path gets long
function M.label(comment, short)
  local path = short and vim.fn.fnamemodify(comment.path, ":t") or M.display(comment.path)
  if not comment.start_line or comment.lines_deleted then
    return path
  end
  if comment.start_line == comment.end_line then
    return string.format("%s:%d", path, comment.start_line)
  end
  return string.format("%s:%d-%d", path, comment.start_line, comment.end_line)
end

local function loaded(bufnr)
  return bufnr ~= nil and vim.api.nvim_buf_is_loaded(bufnr)
end

-- the display mark holds the sign and the virtual text, it ends on the last line so
-- the sign doesn't spill onto the next one. it's redrawn from the tracking mark after
-- edits since it can't follow deletes itself
function M.draw(comment)
  local cfg = require("remark.config").options
  if not (comment.mark and loaded(comment.bufnr)) or not (cfg.signs or cfg.virtual_text) then
    return
  end
  local first_line = vim.split(comment.text, "\n", { plain = true })[1]
  comment.display_mark =
    vim.api.nvim_buf_set_extmark(comment.bufnr, M.ns, comment.start_line - 1, 0, {
      id = comment.display_mark,
      end_row = comment.end_line - 1,
      end_col = 0,
      invalidate = true,
      sign_text = cfg.signs and cfg.sign_text or nil,
      sign_hl_group = cfg.signs and "RemarkSign" or nil,
      virt_text = cfg.virtual_text and { { "■ " .. first_line, "RemarkText" } } or nil,
    })
end

local function forget(comment)
  comment.bufnr, comment.mark, comment.display_mark = nil, nil, nil
end

-- the tracking mark ends at the start of the line after the range, so deleting the
-- range's last line pulls the end up instead of onto the next line
function M.attach(comment, bufnr)
  if not comment.start_line or comment.lines_deleted or not loaded(bufnr) then
    return
  end
  if comment.end_line > vim.api.nvim_buf_line_count(bufnr) then
    return
  end
  comment.bufnr = bufnr
  comment.mark = vim.api.nvim_buf_set_extmark(bufnr, M.ns, comment.start_line - 1, 0, {
    end_row = comment.end_line,
    end_col = 0,
    end_right_gravity = false,
    invalidate = true,
  })
  M.draw(comment)
end

function M.detach(comment)
  if comment.mark and loaded(comment.bufnr) then
    vim.api.nvim_buf_del_extmark(comment.bufnr, M.ns, comment.mark)
    if comment.display_mark then
      vim.api.nvim_buf_del_extmark(comment.bufnr, M.ns, comment.display_mark)
    end
  end
  forget(comment)
end

-- pulls current line numbers from the extmark, keeps the last known ones if it's gone.
-- lines_deleted is set while the range is deleted, undo can bring the lines back
-- returns true when they were updated
function M.refresh(comment)
  if not (comment.mark and loaded(comment.bufnr)) then
    return false
  end
  local pos =
    vim.api.nvim_buf_get_extmark_by_id(comment.bufnr, M.ns, comment.mark, { details = true })
  if not pos[1] then
    return false
  end
  comment.lines_deleted = pos[3].invalid or nil
  if comment.lines_deleted then
    return false
  end
  comment.start_line = pos[1] + 1
  comment.end_line = math.max(pos[3].end_row, comment.start_line)
  return true
end

function M.read_lines(comment)
  if not comment.start_line then
    return nil
  end
  if loaded(comment.bufnr) then
    return vim.api.nvim_buf_get_lines(
      comment.bufnr,
      comment.start_line - 1,
      comment.end_line,
      false
    )
  end
  if vim.fn.filereadable(comment.path) == 1 then
    local lines = vim.fn.readfile(comment.path, "", comment.end_line)
    return vim.list_slice(lines, comment.start_line, comment.end_line)
  end
end

-- true when the saved lines sit at start in lines
local function matches(lines, saved, start)
  for i, line in ipairs(saved) do
    if lines[start + i - 1] ~= line then
      return false
    end
  end
  return true
end

-- moves a saved remark to the nearest place its lines are now, the file may have
-- changed since it was saved. stale when they're gone, it keeps its old line numbers
local function anchor(comment, lines)
  local saved = comment.lines
  if not (comment.start_line and saved and #saved > 0) or comment.lines_deleted then
    return
  end
  if lines then
    for d = 0, #lines do
      local above, below = comment.start_line - d, comment.start_line + d
      if above < 1 and below > #lines then
        break
      end
      local start = (above >= 1 and matches(lines, saved, above)) and above
        or (matches(lines, saved, below) and below)
      if start then
        comment.start_line, comment.end_line = start, start + #saved - 1
        comment.stale = nil
        return
      end
    end
  end
  comment.stale = true
end

-- places remarks loaded from disk, reading each file once
function M.restore(comments)
  local buffers = {}
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if loaded(bufnr) then
      buffers[vim.api.nvim_buf_get_name(bufnr)] = bufnr
    end
  end
  local files = {}
  for _, c in ipairs(comments) do
    local bufnr = buffers[c.path]
    if c.start_line and files[c.path] == nil then
      if bufnr then
        files[c.path] = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      else
        files[c.path] = vim.fn.filereadable(c.path) == 1 and vim.fn.readfile(c.path) or false
      end
    end
    anchor(c, files[c.path] or nil)
    M.attach(c, bufnr)
  end
end

local group = vim.api.nvim_create_augroup("remark", { clear = true })

vim.api.nvim_create_autocmd("VimLeavePre", {
  group = group,
  callback = function()
    require("remark.session").save()
  end,
})

vim.api.nvim_create_autocmd("BufUnload", {
  group = group,
  callback = function(args)
    for _, c in ipairs(require("remark.session").loaded()) do
      if c.bufnr == args.buf then
        M.refresh(c)
        forget(c)
      end
    end
  end,
})

vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
  group = group,
  callback = function(args)
    for _, c in ipairs(require("remark.session").loaded()) do
      if c.bufnr == args.buf and M.refresh(c) then
        M.draw(c)
      end
    end
  end,
})

vim.api.nvim_create_autocmd("BufReadPost", {
  group = group,
  callback = function(args)
    local path = M.path(args.buf)
    for _, c in ipairs(require("remark.session").loaded()) do
      if c.path == path and not c.mark then
        M.attach(c, args.buf)
      end
    end
  end,
})

return M
