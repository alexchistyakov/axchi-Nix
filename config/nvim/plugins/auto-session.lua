local auto_session = require("auto-session")

auto_session.setup({
  -- `nvim` or `nvim <dir>` reopens that directory's files; hot-exit.lua brings back their unsaved edits
  auto_restore = true,
  suppressed_dirs = { "~/", "~/Dev/", "~/Downloads", "~/Documents", "~/Desktop/" },
  bypass_save_filetypes = { "alpha" },
})

local keymap = vim.keymap

keymap.set("n", "<leader>wr", "<cmd>SessionRestore<CR>", { desc = "Restore session for cwd" }) -- restore last workspace session for current directory
keymap.set("n", "<leader>ws", "<cmd>SessionSave<CR>", { desc = "Save session for auto session root dir" }) -- save workspace session for current working directory
