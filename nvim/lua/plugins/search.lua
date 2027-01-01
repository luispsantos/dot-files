local telescope = require 'telescope'
local themes = require 'telescope.themes'
local builtin = require 'telescope.builtin'

telescope.setup {
  extensions = { ['ui-select'] = { themes.get_dropdown() } },
}

-- fzf is a compiled extension; search still works if its build failed
pcall(telescope.load_extension, 'fzf')
telescope.load_extension 'ui-select'

local function map(lhs, rhs, desc, mode)
  vim.keymap.set(mode or 'n', lhs, rhs, { desc = desc })
end

map('<leader>sf', builtin.find_files, 'Search files')
map('<leader>sg', builtin.live_grep, 'Search text')
map('<leader>sw', builtin.grep_string, 'Search word or selection', { 'n', 'x' })
map('<leader>*', builtin.grep_string, 'Search word or selection', { 'n', 'x' })
map('<leader>s.', builtin.oldfiles, 'Search recent files')
map('<leader>sr', builtin.resume, 'Resume last search')
map('<leader>sd', builtin.diagnostics, 'Search diagnostics')
map('<leader>sh', builtin.help_tags, 'Search help')
map('<leader>sk', builtin.keymaps, 'Search keymaps')
map('<leader>sc', builtin.commands, 'Search commands')
map('<leader>ss', builtin.builtin, 'Search pickers')
map('<leader><leader>', builtin.buffers, 'Open buffers')
map('<leader>/', function()
  builtin.current_buffer_fuzzy_find(themes.get_dropdown { winblend = 10, previewer = false })
end, 'Search in current buffer')
map('<leader>s/', function()
  builtin.live_grep { grep_open_files = true, prompt_title = 'Live Grep in Open Files' }
end, 'Search text in open files')
map('<leader>sn', function()
  -- The deployed files are symlinks into the dotfiles repository
  builtin.find_files { cwd = vim.fn.stdpath 'config', follow = true }
end, 'Search Neovim config')
