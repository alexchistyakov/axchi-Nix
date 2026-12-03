{ pkgs, ... }:
let
  # Installed under pack/*/opt and loaded by lz.n specs in config/nvim/plugins
  lazy = plugin: {
    inherit plugin;
    optional = true;
  };
in
{
  programs = {
    neovim = {
      enable = true;
      defaultEditor = true;
      viAlias = true;
      vimAlias = true;
      vimdiffAlias = true;
      withNodeJs = true;
      withRuby = true;
      withPython3 = true;
      extraPackages = with pkgs; [
        lua-language-server
        gopls
        xclip
        luajitPackages.lua-lsp
        nil
        rust-analyzer
        #nodePackages.bash-language-server
        yaml-language-server
        pyright
        marksman
      ];
      plugins = with pkgs.vimPlugins; [
        lz-n
        alpha-nvim
        auto-session
        bufferline-nvim
        dressing-nvim
        indent-blankline-nvim
        nui-nvim
        fine-cmdline-nvim
        nvim-treesitter.withAllGrammars
        lualine-nvim
        nvim-web-devicons
        nvim-surround
        nvim-lspconfig
        comment-nvim
        nvim-ts-context-commentstring
        plenary-nvim
        neodev-nvim
        todo-comments-nvim
        vim-tmux-navigator
        (lazy nvim-cmp)
        (lazy nvim-autopairs)
        (lazy cmp-nvim-lsp)
        (lazy cmp-buffer)
        (lazy cmp-path)
        (lazy luasnip)
        (lazy cmp_luasnip)
        (lazy friendly-snippets)
        (lazy lspkind-nvim)
        (lazy telescope-nvim)
        (lazy telescope-fzf-native-nvim)
        (lazy nvim-tree-lua)
      ];
      extraConfig = ''
        set noemoji
        nnoremap : <cmd>FineCmdline<CR>
      '';
      initLua = ''
        vim.loader.enable()
        vim.g.lz_n = {
          -- packadd skips after/plugin once startup is over, and the cmp sources register there
          load = function(name)
            vim.cmd.packadd(name)
            local scripts = vim.fn.globpath(vim.o.packpath, "pack/*/opt/" .. name .. "/after/plugin/**/*.{vim,lua}", false, true)
            for _, script in ipairs(scripts) do
              vim.cmd.source(script)
            end
          end,
        }
        ${builtins.readFile ./nvim/options.lua}
        ${builtins.readFile ./nvim/keymaps.lua}
        ${builtins.readFile ./nvim/plugins/alpha.lua}
        ${builtins.readFile ./nvim/plugins/autopairs.lua}
        ${builtins.readFile ./nvim/plugins/auto-session.lua}
        ${builtins.readFile ./nvim/plugins/hot-exit.lua}
        ${builtins.readFile ./nvim/plugins/comment.lua}
        ${builtins.readFile ./nvim/plugins/cmp.lua}
        ${builtins.readFile ./nvim/plugins/lsp.lua}
        ${builtins.readFile ./nvim/plugins/nvim-tree.lua}
        ${builtins.readFile ./nvim/plugins/telescope.lua}
        ${builtins.readFile ./nvim/plugins/todo-comments.lua}
        ${builtins.readFile ./nvim/plugins/treesitter.lua}
        ${builtins.readFile ./nvim/plugins/fine-cmdline.lua}
        require("ibl").setup()
        require("bufferline").setup{}
        require("lualine").setup({
          options = { icons_enabled = true },
        })
      '';
    };
  };
}
