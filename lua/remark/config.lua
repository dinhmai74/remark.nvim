local M = {}

M.defaults = {
  -- where :RemarkView opens: "vsplit", "split", "tab" or "current"
  open = "vsplit",
  -- include the commented code in exports
  snippets = true,
  signs = true,
  sign_text = "▎",
  -- show the remark's first line at the end of its first code line
  virtual_text = false,
  -- save the review to stdpath("data") so it's still there after quitting
  persist = false,
  github = {
    -- "copy" copies the gh command, "run" runs it to create the pending review
    mode = "copy",
    -- w/ mode = "run", open the pr's files tab in the browser to submit the review
    open = false,
  },
  gitlab = {
    mode = "copy",
    open = false,
  },
}

M.options = vim.deepcopy(M.defaults)

function M.setup(opts)
  M.options = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), opts or {})
  return M.options
end

return M
