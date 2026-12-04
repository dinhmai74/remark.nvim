local remote = require("remark.exporters.remote")
local M = { run = remote.run }

local function run(cmd, stdin)
  local out, err = M.run(cmd, stdin)
  if not out then
    error(err, 0)
  end
  return out
end

local function lines(patch)
  local out, old, new = {}, nil, nil
  for line in vim.gsplit(patch, "\n", { plain = true }) do
    local a, b = line:match("^@@ %-(%d+),?%d* %+(%d+),?%d* @@")
    if a then
      old, new = tonumber(a), tonumber(b)
    elseif old then
      local first = line:sub(1, 1)
      if first == " " then
        out[new] = { old_line = old, new_line = new }
        old, new = old + 1, new + 1
      elseif first == "+" then
        out[new] = { new_line = new }
        new = new + 1
      elseif first == "-" then
        old = old + 1
      end
    end
  end
  return out
end

local function notes(review, ctx)
  local drafts, paths = {}, {}
  for _, c in ipairs(review.comments) do
    local path = remote.repo_path(ctx.paths[c.path], ctx.root)
    local file = ctx.files[path]
    local line = file and c.start_line and c.start_line == c.end_line and file.lines[c.start_line]
    if file and (not c.start_line or line) then
      local position = vim.tbl_extend("force", ctx.refs, {
        position_type = line and "text" or "file",
        old_path = file.old_path,
        new_path = path,
      }, line or {})
      drafts[#drafts + 1] = { note = c.text, position = position }
      paths[path] = true
    else
      local label = require("remark.locations").label(c)
      drafts[#drafts + 1] = { note = string.format("`%s`\n\n%s", label, c.text) }
    end
  end
  return drafts, vim.tbl_keys(paths)
end

local function drift(root, mr, paths)
  local warnings = {}
  local head = M.run({ "git", "-C", root, "rev-parse", "HEAD" })
  if head and vim.trim(head) ~= mr.diff_refs.head_sha then
    warnings[#warnings + 1] = string.format("local HEAD isn't !%d's head commit", mr.iid)
  end
  if #paths > 0 then
    local status =
      M.run(vim.list_extend({ "git", "-C", root, "status", "--porcelain", "--" }, paths))
    if status and vim.trim(status) ~= "" then
      warnings[#warnings + 1] = "commented files have uncommitted changes"
    end
  end
  return warnings
end

local function copy(cmd, drafts)
  local args = vim.tbl_map(function(arg)
    if arg:match("^[%w_/.:=-]+$") then
      return arg
    end
    return "'" .. arg:gsub("'", "'\\''") .. "'"
  end, cmd)
  local command = table.concat(args, " ") .. " <<'REMARK_EOF'"
  local script = { "(", "set -e" }
  for _, draft in ipairs(drafts) do
    vim.list_extend(script, { command, vim.json.encode(draft), "REMARK_EOF" })
  end
  script[#script + 1] = ")"
  return require("remark.ui").copy(table.concat(script, "\n")) and "clipboard" or "unnamed register"
end

function M.export(review)
  local opts = require("remark.config").options.gitlab
  if opts.mode ~= "copy" and opts.mode ~= "run" then
    error(string.format("gitlab.mode must be 'copy' or 'run', got '%s'", tostring(opts.mode)), 0)
  end
  if vim.fn.executable("glab") == 0 then
    error("glab isn't installed, see https://gitlab.com/gitlab-org/cli", 0)
  end

  local ui = require("remark.ui")
  local cwd, paths = vim.fn.getcwd(), {}
  local locations = require("remark.locations")
  for _, c in ipairs(review.comments) do
    paths[c.path] = locations.is_uri(c.path) and c.path or vim.fn.fnamemodify(c.path, ":p")
  end

  ui.notify("fetching the mr from gitlab...")
  remote.start("gitlab", function()
    local mr = vim.json.decode(run({ "glab", "mr", "view", "--output", "json" }))
    local root = vim.trim(run({ "git", "-C", cwd, "rev-parse", "--show-toplevel" }))
    local host = mr.web_url:match("^https?://([^/]+)")
    local endpoint = string.format("projects/%d/merge_requests/%d", mr.target_project_id, mr.iid)
    local refs = mr.diff_refs
    if not refs or refs == vim.NIL or not refs.head_sha or refs.head_sha == "" then
      error("GitLab is still preparing the merge request diff, try again shortly", 0)
    end

    local files = {}
    local diff = run({
      "glab",
      "api",
      endpoint .. "/diffs",
      "--hostname",
      host,
      "--paginate",
      "--output",
      "ndjson",
    })
    for entry in vim.gsplit(diff, "\n", { plain = true, trimempty = true }) do
      local file = vim.json.decode(entry)
      if not file.deleted_file then
        files[file.new_path] = { old_path = file.old_path, lines = lines(file.diff) }
      end
    end

    local drafts, touched =
      notes(review, { root = root, paths = paths, files = files, refs = refs })
    local warnings = drift(root, mr, touched)
    local cmd = {
      "glab",
      "api",
      endpoint .. "/draft_notes",
      "--hostname",
      host,
      "--method",
      "POST",
      "--header",
      "Content-Type: application/json",
      "--input",
      "-",
      "--silent",
    }
    if opts.mode == "copy" then
      local where = copy(cmd, drafts)
      ui.notify(
        string.format(
          "copied glab commands for !%d to the %s, run them to create %d draft notes",
          mr.iid,
          where,
          #drafts
        )
      )
      for _, warning in ipairs(warnings) do
        ui.notify(warning .. ", line numbers might be off", vim.log.levels.WARN)
      end
      return
    end

    if #warnings > 0 then
      local choice = remote.select({ "Yes", "No" }, {
        prompt = table.concat(warnings, ", ") .. ". Line numbers may be off. Create drafts?",
      })
      if choice ~= "Yes" then
        return
      end
    end

    for i, draft in ipairs(drafts) do
      local out, err = M.run(cmd, vim.json.encode(draft))
      if not out then
        error(
          string.format("created %d of %d draft notes for !%d: %s", i - 1, #drafts, mr.iid, err),
          0
        )
      end
    end
    ui.notify(string.format("created %d draft notes for !%d: %s", #drafts, mr.iid, mr.web_url))
    if opts.open then
      local _, err = vim.ui.open(mr.web_url .. "/diffs")
      if err then
        ui.notify("couldn't open the mr: " .. err, vim.log.levels.WARN)
      end
    end
  end)
end

return M
