-- Ctrl-h/j/k/l move between Neovim windows and tmux panes, Ctrl-\ goes back.
-- vim-tmux-navigator defines those mappings itself; tmux.conf has the other half.

-- Harpoon: pin files, then jump to the first four with F1-F4
local harpoon = require 'harpoon'
harpoon:setup()

local function map(lhs, rhs, desc)
  vim.keymap.set('n', lhs, rhs, { desc = 'Harpoon: ' .. desc })
end

for i = 1, 4 do
  map('<F' .. i .. '>', function()
    harpoon:list():select(i)
  end, 'go to file ' .. i)
end

map('<C-e>', function()
  harpoon.ui:toggle_quick_menu(harpoon:list())
end, 'menu')
map('<leader>ha', function()
  harpoon:list():add()
end, 'add file')
map('<leader>hr', function()
  harpoon:list():remove()
end, 'remove file')
map('<leader>hR', function()
  local index = tonumber(vim.fn.input 'Remove index: ')
  if index then
    harpoon:list():remove_at(index)
  end
end, 'remove file by index')
map('<leader>hp', function()
  harpoon:list():prev()
end, 'previous file')
map('<leader>hn', function()
  harpoon:list():next()
end, 'next file')
map('<leader>hc', function()
  harpoon:list():clear()
end, 'clear all')
