# remark.nvim

Leave comments on code while you review it, then hand them all to your AI assistant or GitHub in one go.

<img width="960" height="607" alt="Screen Recording 2026-12-07 at 22 15 58" src="https://github.com/user-attachments/assets/9fc76fce-a67d-40bd-9b18-b8be503a687d" />

## Features

- **Review your way** - works with any diff plugin or plain buffers, no git needed
- **Line, range and file comments** - from normal mode, visual mode or `:RemarkComment!`
- **Comments follow your edits** - line numbers stay right as the code changes, and files are never modified
- **One command to export** - `:RemarkDone` copies everything, w/ code snippets, ready to paste into Claude Code, Codex, OpenCode etc
- **GitHub reviews** - `:RemarkExport github` turns your comments into a pending review on the PR

## Requirements

- Neovim >= 0.12
- Optional: [GitHub CLI](https://cli.github.com) for `:RemarkExport github`

Works well with:
- [diffbandit.nvim](https://github.com/CoreyKaylor/diffbandit.nvim) - Jetbrains style diffs, nice UI
- [zdiff.nvim](https://github.com/martindur/zdiff.nvim) - every changed file in one buffer, like Zed's multi-buffer diff. `<CR>` jumps to the source line to comment on
- [codediff.nvim](https://github.com/esmuellert/codediff.nvim) - VSCode style side by side diffs
- [diffview.nvim](https://github.com/sindrets/diffview.nvim) - cycle through diffs for any git rev
- [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim) - jump between hunks (`:Gitsigns nav_hunk next`) and preview them right in the file, so you can comment as you go

## Installation

```lua
-- vim.pack
vim.pack.add({ "https://github.com/smnatale/remark.nvim" })

-- lazy.nvim
{ "smnatale/remark.nvim", opts = {} }
```

## Configuration

`setup()` is optional. These are the defaults:

```lua
require("remark").setup({
  open = "vsplit", -- where :RemarkView opens: "vsplit", "split", "tab", "current"
  snippets = true, -- include the commented code
  signs = true,
  sign_text = "▎",
  virtual_text = false, -- the first line of each remark at the end of its code
  persist = false, -- keep the review after quitting, one per project
  github = {
    mode = "copy", -- "run" creates the pending review w/o copy-pasting
    open = false, -- w/ "run", open the PR in the browser to submit the review
  },
})
```

Want to send reviews somewhere else? Add your own exporter, see `:h remark-exporters`.

## Quick start

```vim
:RemarkComment        " comment on the current line
:'<,'>RemarkComment   " comment on the selected lines
:RemarkComment!       " comment on the whole file
:RemarkDone           " copy the review to the clipboard
```

Suggested mappings:

```lua
vim.keymap.set({ "n", "x" }, "<leader>rc", "<cmd>RemarkComment<cr>")
vim.keymap.set("n", "<leader>rf", "<cmd>RemarkComment!<cr>")
vim.keymap.set("n", "<leader>rd", "<cmd>RemarkDone<cr>")
```

Comments open in a markdown float under the lines you're commenting on, so code blocks and longer notes are easy to write.

| Key | |
| --- | --- |
| `<Esc><CR>` | Save and close |
| `:w` | Save and keep writing |
| `q` / `<Esc>` | Close. Unsaved text is kept as a draft, comment on the same lines again to pick it up |
| `:q!` | Close and throw away unsaved text |

> [!WARNING]
> Comment in the real file, not the diff view itself (zdiff's multi-buffer, diffview's old side, fugitive blobs etc). Those lines don't map to real file lines, so remark refuses and asks you to jump to the source line first.

<details>
<summary>Example output</summary>

````text
Review Comments
===============

File: lua/cart.lua
Lines: 4-6

```lua
for _, item in ipairs(items) do
  total = total + item.price
end
```

Comment:
Should we account for items that don't have a price?
````

</details>

## Workflows

**Reviewing AI-written code**

1. Open the changes in your diff plugin and jump to the source line
2. `:RemarkComment` on anything you want changed
3. `:RemarkDone` to copy the review
4. Paste it into Claude Code, Codex, OpenCode etc and let it fix things
5. Your comments stick around, so check the fixes against them

**Reviewing a PR**

1. `gh pr checkout 123`
2. `:RemarkComment` as usual
3. `:RemarkExport github` to copy a `gh` command, then run it in your terminal
4. Check the pending review on GitHub and submit

Set `github = { mode = "run" }` to create the review directly instead of copying a command. Comments on changed lines go inline and file comments become file level comments. Anything GitHub won't take inline goes in the review body, so nothing gets lost. See `:h remark-github`.

## Commands

| Command | |
| --- | --- |
| `:[range]RemarkComment[!]` | Comment on the line, range or selection. `!` for the whole file |
| `:RemarkComments` | Pick a comment and jump to it |
| `:RemarkEdit` / `:RemarkDelete` | Edit or delete the comment under the cursor, or pick one |
| `:RemarkDone` | Copy the review to the clipboard |
| `:RemarkView` | Open the review in a scratch buffer |
| `:RemarkExport [name]` | Export w/ `clipboard`, `buffer`, `github`, `quickfix`, `loclist` or your own |
| `:RemarkStart[!]` / `:RemarkClear[!]` | Start fresh or clear all comments, both ask first unless you add `!` |

Comments stick around after exporting, so you can keep going and export again. Set `persist = true` to keep them after you quit Neovim too, one review per project, until you clear them. If you comment on another git branch, it asks first if you want to start a new review.

Clipboard or GitHub export not working? Run `:checkhealth remark`.

## Recipes

Exporters and setups shared by users. Add your own in [Discussions](https://github.com/smnatale/remark.nvim/discussions), see `:h remark-exporters`.

- [Bitbucket exporter](https://github.com/smnatale/remark.nvim/discussions/48) w/ [bitbucket-cli](https://github.com/avivsinai/bitbucket-cli)
