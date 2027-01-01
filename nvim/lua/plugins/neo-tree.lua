-- File explorer sidebar, on trial. To remove it: delete this file, its
-- `require` in init.lua, and neo-tree.nvim and nui.nvim in config/plugins.lua.

local config = {
  filesystem = {
    -- `nvim some/dir` keeps using Neovim's own directory listing
    hijack_netrw_behavior = 'disabled',
    window = { mappings = { ['\\'] = 'close_window' } },
    filtered_items = {
      visible = true, -- Show hidden and ignored files, dimmed
      hide_dotfiles = true,
      hide_gitignored = true,
      never_show = {
        '.DS_Store',
        '__pycache__',
        '.git',
        '.mypy_cache',
        '.pytest_cache',
        '.ruff_cache',
        '.cenv',
      },
    },
  },
}

if not vim.g.have_nerd_font then
  config.default_component_configs = {
    indent = { expander_collapsed = '+', expander_expanded = '-' },
    icon = { folder_closed = '+', folder_open = '-', folder_empty = '-', default = ' ' },
    git_status = {
      symbols = {
        added = 'A',
        deleted = 'D',
        modified = 'M',
        renamed = 'R',
        untracked = '?',
        ignored = '',
        unstaged = '',
        staged = 'S',
        conflict = '!',
      },
    },
  }
end

require('neo-tree').setup(config)

vim.keymap.set('n', '\\', '<cmd>Neotree reveal<cr>', { desc = 'File explorer', silent = true })
