-- Reviewing changes, including those made by coding agents.
-- If Diffview ever breaks, see "Diff fallbacks" in nvim/README.md.

local gitsigns = require 'gitsigns'

gitsigns.setup {
  signs = {
    add = { text = '+' },
    change = { text = '~' },
    delete = { text = '_' },
    topdelete = { text = '‾' },
    changedelete = { text = '~' },
  },
  current_line_blame = true,
  current_line_blame_formatter = ' <summary> • <author_time:%m-%d-%Y %H:%M:%S> • <author> • <abbrev_sha>',
  on_attach = function(bufnr)
    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buf = bufnr, desc = desc })
    end

    -- In diff windows, keep the built-in ]c and [c
    map('n', ']c', function()
      if vim.wo.diff then
        vim.cmd.normal { ']c', bang = true }
      else
        gitsigns.nav_hunk 'next'
      end
    end, 'Next change')
    map('n', '[c', function()
      if vim.wo.diff then
        vim.cmd.normal { '[c', bang = true }
      else
        gitsigns.nav_hunk 'prev'
      end
    end, 'Previous change')

    map('n', '<leader>gp', gitsigns.preview_hunk, 'Preview hunk')
    map('n', '<leader>gi', gitsigns.preview_hunk_inline, 'Preview hunk inline')
    map('n', '<leader>gs', gitsigns.stage_hunk, 'Stage or unstage hunk')
    map('n', '<leader>gr', gitsigns.reset_hunk, 'Reset hunk')
    map('x', '<leader>gs', function()
      gitsigns.stage_hunk { vim.fn.line '.', vim.fn.line 'v' }
    end, 'Stage selected lines')
    map('x', '<leader>gr', function()
      gitsigns.reset_hunk { vim.fn.line '.', vim.fn.line 'v' }
    end, 'Reset selected lines')
    map('n', '<leader>gS', gitsigns.stage_buffer, 'Stage file')
    map('n', '<leader>gR', gitsigns.reset_buffer, 'Reset file')
    map('n', '<leader>gb', function()
      gitsigns.blame_line { full = true }
    end, 'Blame line')
    map('n', '<leader>gd', gitsigns.diffthis, 'Diff file against index')
    map('n', '<leader>gD', function()
      gitsigns.diffthis '@'
    end, 'Diff file against last commit')
    map('n', '<leader>tb', gitsigns.toggle_current_line_blame, 'Toggle inline blame')
    map('n', '<leader>tw', gitsigns.toggle_word_diff, 'Toggle word diff')
    map({ 'o', 'x' }, 'ih', gitsigns.select_hunk, 'Hunk')
  end,
}

-- These cover the whole repository, so they work from any buffer
vim.keymap.set('n', '<leader>gq', function()
  gitsigns.setqflist 'all'
end, { desc = 'All hunks to quickfix' })

require('diffview').setup { use_icons = vim.g.have_nerd_font }

vim.keymap.set('n', '<leader>gv', '<cmd>DiffviewOpen<cr>', { desc = 'Review all changes' })
vim.keymap.set('n', '<leader>gf', '<cmd>DiffviewFileHistory %<cr>', { desc = 'File history' })
vim.keymap.set('n', '<leader>gx', '<cmd>DiffviewClose<cr>', { desc = 'Close review' })
vim.keymap.set('n', '<leader>hh', '<cmd>DiffviewFileHistory<cr>', { desc = 'Repo history' })
