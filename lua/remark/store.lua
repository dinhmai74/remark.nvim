-- reads and writes the saved review, one file per project
local M = {}

local VERSION = 1

-- the git root, or the cwd outside a repo, so a :cd into a subfolder finds the same review
function M.root()
  local cwd = vim.fn.getcwd()
  return vim.fs.root(cwd, ".git") or cwd
end

-- nil outside a repo, on a detached HEAD or without git
function M.branch(root)
  local ok, result = pcall(function()
    return vim.system({ "git", "branch", "--show-current" }, { cwd = root, text = true }):wait()
  end)
  if not ok or result.code ~= 0 then
    return nil
  end
  local branch = vim.trim(result.stdout)
  return branch ~= "" and branch or nil
end

function M.file(root)
  local name = vim.fn.sha256(root) .. ".json"
  return vim.fs.joinpath(vim.fn.stdpath("data"), "remark", name)
end

-- nil when there's no saved review, nil + err when it can't be read
function M.read(path)
  if vim.fn.filereadable(path) == 0 then
    return nil
  end
  local ok, data = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"), {
      luanil = { object = true },
    })
  end)
  if not ok or type(data) ~= "table" or data.version ~= VERSION then
    return nil, "can't read saved review " .. path
  end
  data.version = nil
  return data
end

-- writes to a temp file first so a crash mid write can't leave half a review
function M.write(path, review)
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  local tmp = path .. ".tmp"
  vim.fn.writefile({ vim.json.encode(vim.tbl_extend("force", review, { version = VERSION })) }, tmp)
  assert(os.rename(tmp, path))
end

function M.remove(path)
  os.remove(path)
end

return M
