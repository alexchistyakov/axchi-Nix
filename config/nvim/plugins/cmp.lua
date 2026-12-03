require("lz.n").load({
  { "luasnip", lazy = true },
  { "friendly-snippets", lazy = true },
  { "lspkind.nvim", lazy = true },
  { "cmp-nvim-lsp", lazy = true },
  { "cmp-buffer", lazy = true },
  { "cmp-path", lazy = true },
  { "cmp_luasnip", lazy = true },
  {
    "nvim-cmp",
    event = "InsertEnter",
    before = function()
      require("lz.n").trigger_load({ "luasnip", "friendly-snippets", "lspkind.nvim" })
    end,
    after = function()
      -- The sources register themselves with cmp, so they load after it
      require("lz.n").trigger_load({ "cmp-nvim-lsp", "cmp-buffer", "cmp-path", "cmp_luasnip" })

      local cmp = require("cmp")
      local luasnip = require("luasnip")
      local lspkind = require("lspkind")

      -- loads vscode style snippets from installed plugins (e.g. friendly-snippets)
      require("luasnip.loaders.from_vscode").lazy_load()

      cmp.setup({
        completion = {
          completeopt = "menu,menuone,preview,noselect",
        },
        snippet = { -- configure how nvim-cmp interacts with snippet engine
          expand = function(args)
            luasnip.lsp_expand(args.body)
          end,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-k>"] = cmp.mapping.select_prev_item(), -- previous suggestion
          ["<C-j>"] = cmp.mapping.select_next_item(), -- next suggestion
          ["<C-b>"] = cmp.mapping.scroll_docs(-4),
          ["<C-f>"] = cmp.mapping.scroll_docs(4),
          ["<C-Space>"] = cmp.mapping.complete(), -- show completion suggestions
          ["<C-e>"] = cmp.mapping.abort(), -- close completion window
          ["<CR>"] = cmp.mapping.confirm({ select = false }),
        }),
        -- sources for autocompletion
        sources = cmp.config.sources({
          { name = "nvim_lsp" }, -- language servers
          { name = "luasnip" }, -- snippets
          { name = "buffer" }, -- text within current buffer
          { name = "path" }, -- file system paths
        }),

        -- configure lspkind for vs-code like pictograms in completion menu
        formatting = {
          format = lspkind.cmp_format({
            maxwidth = 50,
            ellipsis_char = "...",
          }),
        },
      })
    end,
  },
})
