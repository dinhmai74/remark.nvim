local remote = require("remark.exporters.remote")
local M = { run = remote.run, repo_path = remote.repo_path }

local escapes = { a = "\a", b = "\b", t = "\t", n = "\n", v = "\v", f = "\f", r = "\r" }

-- git wraps paths w/ unusual characters in quotes w/ C style escapes,
-- e.g. "b/caf\303\251.md", non-ASCII bytes are \ooo octal
local function unquote(s)
  if not s:match('^".*"$') then
    return s
  end
  -- one pass so an escaped backslash before digits isn't read as octal
  return (
    s:sub(2, -2):gsub("\\(.%d?%d?)", function(e)
      if e:match("^%d%d%d$") then
        return string.char(tonumber(e, 8))
      end
      local c = e:sub(1, 1)
      return (escapes[c] or c) .. e:sub(2)
    end)
  )
end

-- the new side of a diff header path, nil for /dev/null
local function new_path(s)
  return unquote(s):match("^b/(.+)$")
end

-- { [path] = { [line] = hunk } } for lines on the new side of the diff, which
-- are the only ones github lets you comment on
function M.parse_diff(text)
  local files = {}
  local path, line, hunk = nil, nil, 0
  local in_header = false
  for _, l in ipairs(vim.split(text, "\n", { plain = true })) do
    if l:match("^diff %-%-git ") then
      in_header, path, line = true, nil, nil
      local b = l:match('^diff %-%-git .- ("b/.+")$') or l:match("^diff %-%-git .- (b/.+)$")
      local p = b and new_path(b)
      if p then
        files[p] = files[p] or {}
      end
    elseif in_header and l:match("^%+%+%+ ") then
      path = new_path(l:sub(5))
      if path then
        files[path] = files[path] or {}
      end
    elseif l:match("^@@") then
      in_header = false
      line = tonumber(l:match("^@@ %-%d+,?%d* %+(%d+)"))
      hunk = hunk + 1
    -- line is nil until the first @@, so header lines never get here
    elseif path and line then
      local c = l:sub(1, 1)
      if c == "+" or c == " " then
        files[path][line] = hunk
        line = line + 1
      end
    end
  end
  return files
end

-- the whole range has to sit inside one hunk
local function in_one_hunk(lines, start_line, end_line)
  local hunk = lines[start_line]
  if not hunk then
    return false
  end
  for l = start_line + 1, end_line do
    if lines[l] ~= hunk then
      return false
    end
  end
  return true
end

-- ctx = { root, diff = parse_diff(...) }
function M.plan(review, ctx)
  local plan = { threads = {}, files = {}, folded = {} }
  for _, c in ipairs(review.comments) do
    local path = M.repo_path(c.path, ctx.root)
    local lines = path and ctx.diff[path]
    if lines and not c.start_line then
      table.insert(plan.files, { path = path, body = c.text })
    elseif lines and in_one_hunk(lines, c.start_line, c.end_line) then
      local thread = { path = path, line = c.end_line, side = "RIGHT", body = c.text }
      if c.start_line ~= c.end_line then
        thread.startLine = c.start_line
        thread.startSide = "RIGHT"
      end
      table.insert(plan.threads, thread)
    else
      local loc = { path = path or c.path, start_line = c.start_line, end_line = c.end_line }
      table.insert(plan.folded, { label = require("remark.locations").label(loc), body = c.text })
    end
  end
  return plan
end

-- github only takes inline comments on changed lines, everything else goes in the review body
function M.body(plan)
  if #plan.folded == 0 then
    return nil
  end
  local lines = { "Remarks that aren't on lines changed in this PR:", "" }
  for _, f in ipairs(plan.folded) do
    local text = vim.split(f.body, "\n", { plain = true })
    table.insert(lines, string.format("- `%s`: %s", f.label, text[1]))
    for i = 2, #text do
      table.insert(lines, "  " .. text[i])
    end
  end
  return table.concat(lines, "\n")
end

-- one graphql request that creates a pending review, see :h remark-github
function M.request(pr, plan)
  local defs = {
    "$pr: ID!",
    "$commit: GitObjectID",
    "$body: String",
    "$threads: [DraftPullRequestReviewThread]",
  }
  local fields = {
    "review: addPullRequestReview(input: {pullRequestId: $pr, commitOID: $commit, "
      .. "body: $body, threads: $threads}) { pullRequestReview { url } }",
  }
  local vars = { pr = pr.id, commit = pr.headRefOid, body = M.body(plan), threads = plan.threads }
  -- review threads can't be file level, so those get added to the pending review after
  for i, f in ipairs(plan.files) do
    table.insert(defs, string.format("$path%d: String!, $body%d: String!", i, i))
    table.insert(
      fields,
      string.format(
        "file%d: addPullRequestReviewThread(input: {pullRequestId: $pr, path: $path%d, "
          .. "body: $body%d, subjectType: FILE}) { thread { id } }",
        i,
        i,
        i
      )
    )
    vars["path" .. i] = f.path
    vars["body" .. i] = f.body
  end
  return {
    query = "mutation(" .. table.concat(defs, ", ") .. ") { " .. table.concat(fields, " ") .. " }",
    variables = vars,
  }
end

-- copy mode hands gh the request as a file, heredocs and quoted strings
-- don't work the same in every shell (fish, nushell, PowerShell...)
function M.save_request(pr, request)
  local path = vim.fs.joinpath(vim.fn.stdpath("cache"), "remark", "github-" .. pr.number .. ".json")
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile({ vim.json.encode(request) }, path)
  return path
end

-- double quotes work in every shell, single quotes don't in cmd.exe. the path
-- has no backslashes for nushell to read as escapes, joinpath uses / on windows
function M.command(path)
  return string.format('gh api graphql --input "%s"', path)
end

local function gh(args, stdin)
  local out, err = M.run(vim.list_extend({ "gh" }, args), stdin)
  if not out then
    error(err, 0)
  end
  return out
end

-- line numbers come from the local files, so they're only right if those match the pr
local function check_drift(pr, root, plan)
  local warnings = {}
  local head = M.run({ "git", "rev-parse", "HEAD" })
  if head and vim.trim(head) ~= pr.headRefOid then
    table.insert(
      warnings,
      string.format("local HEAD isn't #%d's head commit, line numbers might be off", pr.number)
    )
  end
  local paths = {}
  for _, t in ipairs(vim.list_extend(vim.list_slice(plan.threads), plan.files)) do
    paths[t.path] = true
  end
  if vim.tbl_isempty(paths) then
    return warnings
  end
  local cmd =
    vim.list_extend({ "git", "-C", root, "status", "--porcelain", "--" }, vim.tbl_keys(paths))
  local status = M.run(cmd)
  if status and vim.trim(status) ~= "" then
    table.insert(
      warnings,
      "commented files have uncommitted changes, line numbers might not match the pr"
    )
  end
  return warnings
end

local function counts(plan, failed_files)
  return string.format(
    "%d inline, %d file, %d in the body",
    #plan.threads,
    #plan.files - (failed_files or 0),
    #plan.folded
  )
end

local function copy(pr, plan, request, warnings)
  local ui = require("remark.ui")
  local command = M.command(M.save_request(pr, request))
  local where = ui.copy(command) and "clipboard" or "unnamed register"
  ui.notify(
    string.format(
      "copied gh command for #%d to the %s (%s), run it to create a pending review",
      pr.number,
      where,
      counts(plan)
    )
  )
  for _, w in ipairs(warnings) do
    ui.notify(w, vim.log.levels.WARN)
  end
end

local function create(pr, plan, request)
  local ui = require("remark.ui")
  ui.notify(string.format("creating pending review for #%d...", pr.number))
  local out, gh_err, stdout =
    M.run({ "gh", "api", "graphql", "--input", "-" }, vim.json.encode(request))
  -- gh exits 1 on any graphql error, but the mutations before the failing one
  -- still happened, so a file comment can fail after the review exists
  local ok, res = pcall(vim.json.decode, out or stdout or "", { luanil = { object = true } })
  local url = ok and vim.tbl_get(res, "data", "review", "pullRequestReview", "url")
  if not out and not url then
    error(gh_err, 0)
  end
  local failures, failed_files = {}, 0
  for _, e in ipairs(not out and res.errors or {}) do
    local i = tonumber(type(e.path) == "table" and tostring(e.path[1]):match("^file(%d+)$"))
    local f = i and plan.files[i]
    failed_files = failed_files + (f and 1 or 0)
    table.insert(
      failures,
      f and string.format("couldn't add the file comment on %s: %s", f.path, e.message)
        or tostring(e.message)
    )
  end
  ui.notify(
    string.format(
      "created pending review for #%d (%s): %s",
      pr.number,
      counts(plan, failed_files),
      url or pr.url
    )
  )
  for _, f in ipairs(failures) do
    ui.notify(f, vim.log.levels.WARN)
  end
  if require("remark.config").options.github.open then
    -- the files tab is where the pending comments show and the review gets submitted
    local _, err = vim.ui.open(pr.url .. "/files")
    if err then
      ui.notify("couldn't open the pr: " .. err, vim.log.levels.WARN)
    end
  end
end

local function run(pr, plan, request, warnings)
  if #warnings > 0 then
    local choice = remote.select({ "Yes", "No" }, {
      prompt = table.concat(warnings, ", ") .. ". Create the review anyway?",
    })
    if choice ~= "Yes" then
      return
    end
  end
  create(pr, plan, request)
end

local modes = { copy = copy, run = run }

function M.export(review)
  local mode = require("remark.config").options.github.mode
  if not modes[mode] then
    error(string.format("github.mode must be 'copy' or 'run', got '%s'", tostring(mode)), 0)
  end
  if vim.fn.executable("gh") == 0 then
    error("gh isn't installed, see https://cli.github.com", 0)
  end
  require("remark.ui").notify("fetching the pr from github...")
  remote.start("github", function()
    local pr = vim.json.decode(gh({ "pr", "view", "--json", "id,number,url,headRefOid" }))
    local root = M.run({ "git", "rev-parse", "--show-toplevel" })
    if not root then
      error("not in a git repo", 0)
    end
    root = vim.trim(root)
    local diff = gh({ "pr", "diff", "--color", "never" })

    local plan = M.plan(review, { root = root, diff = M.parse_diff(diff) })
    modes[mode](pr, plan, M.request(pr, plan), check_drift(pr, root, plan))
  end)
end

return M
