-- Mappings that need no plugin. Plugin mappings live in lua/plugins/.

local map = vim.keymap.set

require('config.colemak').set(vim.g.colemak_navigation)

-- Ctrl-L normally also clears multiple cursors, but it moves between panes
-- here (see plugins/navigation.lua), so Esc does that job.
map('n', '<Esc>', function()
  vim.cmd.nohlsearch()
  vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace 'nvim.multicursor', 0, -1)
end, { desc = 'Clear search highlight and extra cursors' })

map('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

-- Diagnostics
map('n', '<leader>dn', function()
  vim.diagnostic.jump { count = 1 }
end, { desc = 'Next diagnostic' })
map('n', '<leader>dp', function()
  vim.diagnostic.jump { count = -1 }
end, { desc = 'Previous diagnostic' })
map('n', '<leader>dd', vim.diagnostic.open_float, { desc = 'Show diagnostic details' })
map('n', '<leader>dq', vim.diagnostic.setqflist, { desc = 'All diagnostics to quickfix' })
map('n', '<leader>dl', vim.diagnostic.setloclist, { desc = 'Buffer diagnostics to location list' })
map('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Buffer diagnostics to location list' })

map('n', '<leader>j', function()
  if vim.fn.executable 'jq' == 0 then
    return vim.notify('jq is not installed', vim.log.levels.WARN)
  end
  -- Filter through vim.system so invalid JSON never replaces the buffer
  local input = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local result = vim.system({ 'jq', '.' }, { stdin = input, text = true }):wait()
  if result.code ~= 0 then
    return vim.notify(vim.trim(result.stderr), vim.log.levels.ERROR)
  end
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(vim.trim(result.stdout), '\n'))
end, { desc = 'Format JSON with jq' })
