local M = {}

function M.start(name, fn)
  local co = coroutine.create(function()
    local ok, err = pcall(fn)
    if not ok then
      require("remark.ui").notify(name .. " export failed: " .. tostring(err), vim.log.levels.ERROR)
    end
  end)
  assert(coroutine.resume(co))
end

function M.run(cmd, stdin)
  local co, main = coroutine.running()
  local async = co and not main
  local on_exit = async
      and function(res)
        vim.schedule(function()
          assert(coroutine.resume(co, res))
        end)
      end
    or nil
  local ok, proc = pcall(vim.system, cmd, { text = true, stdin = stdin, timeout = 15000 }, on_exit)
  if not ok then
    return nil, tostring(proc)
  end
  local res = async and coroutine.yield() or proc:wait()
  if res.code ~= 0 then
    local err = vim.trim(res.stderr or "")
    return nil, err ~= "" and err or ("exited w/ " .. res.code), res.stdout
  end
  return res.stdout
end

function M.repo_path(path, root)
  if require("remark.locations").is_uri(path) then
    return nil
  end
  local absolute = vim.fn.fnamemodify(path, ":p")
  return vim.fs.relpath(vim.uv.fs_realpath(root) or root, vim.uv.fs_realpath(absolute) or absolute)
end

function M.select(items, opts)
  local co = coroutine.running()
  local answered, choice, waiting = false, nil, false
  vim.ui.select(items, opts, function(c)
    if waiting then
      assert(coroutine.resume(co, c))
    else
      answered, choice = true, c
    end
  end)
  if answered then
    return choice
  end
  waiting = true
  return coroutine.yield()
end

return M
