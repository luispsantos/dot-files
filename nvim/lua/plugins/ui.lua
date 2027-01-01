require('tokyonight').setup {
  styles = { comments = { italic = false } },
}
vim.cmd.colorscheme 'tokyonight-night'

require('which-key').setup {
  delay = 0,
  icons = { mappings = vim.g.have_nerd_font },
  spec = {
    { '<leader>c', group = 'Code', mode = { 'n', 'x' } },
    { '<leader>d', group = 'Diagnostics / document' },
    { '<leader>g', group = 'Git', mode = { 'n', 'x' } },
    { '<leader>h', group = 'Harpoon / history' },
    { '<leader>s', group = 'Search', mode = { 'n', 'x' } },
    { '<leader>t', group = 'Toggle' },
    { '<leader>w', group = 'Workspace' },
    { 'gr', group = 'LSP' },
    { 'gs', group = 'Surround', mode = { 'n', 'x' } },
  },
}

-- Text objects: va), ci', daf ... The next/last variants use capitals because
-- an/in and al/il are built in (`:help treesitter-incremental-selection`).
require('mini.ai').setup {
  mappings = { around_next = 'aN', inside_next = 'iN', around_last = 'aL', inside_last = 'iL' },
  n_lines = 500,
}

-- Surroundings: gsaiw) adds, gsd' deletes, gsr)' replaces. The plugin's own
-- prefix is plain `s`, which would hide Vim's substitute command.
require('mini.surround').setup {
  mappings = {
    add = 'gsa',
    delete = 'gsd',
    find = 'gsf',
    find_left = 'gsF',
    highlight = 'gsh',
    replace = 'gsr',
    suffix_last = '',
    suffix_next = '',
  },
}

local statusline = require 'mini.statusline'
statusline.setup { use_icons = vim.g.have_nerd_font }
---@diagnostic disable-next-line: duplicate-set-field
statusline.section_location = function()
  return '%2l:%-2v'
end
