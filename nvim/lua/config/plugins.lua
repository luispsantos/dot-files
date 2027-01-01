-- Every plugin, managed by Neovim's built-in `vim.pack` (`:help vim.pack`).
--
-- Exact revisions are pinned in nvim-pack-lock.json. Starting Neovim installs
-- what is missing at the pinned revision and never updates anything.
-- Update and rollback steps: nvim/README.md

-- Build steps. Must be registered before vim.pack.add() so that they also run
-- on a first install from the lockfile.
vim.api.nvim_create_autocmd('PackChanged', {
  group = vim.api.nvim_create_augroup('user-pack-build', { clear = true }),
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    if kind == 'delete' then
      return
    end

    if name == 'telescope-fzf-native.nvim' and vim.fn.executable 'make' == 1 then
      local result = vim.system({ 'make' }, { cwd = ev.data.path, text = true }):wait()
      if result.code ~= 0 then
        vim.notify('Building telescope-fzf-native failed:\n' .. result.stderr, vim.log.levels.ERROR)
      end
    end

    -- Parsers must match the plugin revision, after an update or a rollback.
    -- First-time installation is handled in plugins/treesitter.lua.
    if name == 'nvim-treesitter' and kind == 'update' and vim.fn.executable 'tree-sitter' == 1 then
      if not ev.data.active then
        vim.cmd.packadd 'nvim-treesitter'
      end
      require('nvim-treesitter').update()
    end
  end,
})

local function gh(repo)
  return 'https://github.com/' .. repo
end

-- `confirm = false`: revisions come from the reviewed lockfile, so a new
-- machine installs them without prompting.
vim.pack.add({
  -- Shared library: telescope, harpoon, neo-tree
  gh 'nvim-lua/plenary.nvim',

  -- Appearance and editing
  gh 'folke/tokyonight.nvim',
  gh 'folke/which-key.nvim',
  gh 'nvim-mini/mini.nvim',
  gh 'tpope/vim-sleuth',

  -- Navigation
  gh 'christoomey/vim-tmux-navigator',
  { src = gh 'ThePrimeagen/harpoon', version = 'harpoon2' },

  -- File explorer, on trial. nui.nvim is used only by neo-tree.
  gh 'MunifTanjim/nui.nvim',
  { src = gh 'nvim-neo-tree/neo-tree.nvim', version = 'v3.x' },

  -- Search
  gh 'nvim-telescope/telescope.nvim',
  gh 'nvim-telescope/telescope-fzf-native.nvim',
  gh 'nvim-telescope/telescope-ui-select.nvim',

  -- Git review
  gh 'lewis6991/gitsigns.nvim',
  gh 'sindrets/diffview.nvim',

  -- Languages
  { src = gh 'nvim-treesitter/nvim-treesitter', version = 'main' },
  gh 'neovim/nvim-lspconfig',
  gh 'stevearc/conform.nvim',
}, { confirm = false })
