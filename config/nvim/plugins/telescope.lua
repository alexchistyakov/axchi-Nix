require("lz.n").load({
  "telescope.nvim",
  cmd = "Telescope",
  keys = {
    { "<leader>ff", function() require("telescope.builtin").find_files() end },
    { "<leader>lg", function() require("telescope.builtin").live_grep() end },
    { "<leader>fb", function() require("telescope.builtin").buffers() end },
    { "<leader>fh", function() require("telescope.builtin").help_tags() end },
    { "<leader>ft", "<cmd>TodoTelescope<cr>", desc = "Find todos" },
  },
  before = function()
    vim.cmd.packadd("telescope-fzf-native.nvim")
  end,
  after = function()
    require('telescope').setup({
    	extensions = {
      	fzf = {
        	fuzzy = true,                    -- false will only do exact matching
        	override_generic_sorter = true,  -- override the generic sorter
        	override_file_sorter = true,     -- override the file sorter
        	case_mode = "smart_case",        -- or "ignore_case" or "respect_case"
                                         -- the default case_mode is "smart_case"
      	}
    	}
    })

    require('telescope').load_extension('fzf')
  end,
})
