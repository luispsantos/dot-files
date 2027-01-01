-- See `:help option-list`

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- Set to true after selecting a Nerd Font in the terminal
vim.g.have_nerd_font = false

-- Colemak-DH movement on r/s/f/t. Off by default; see lua/config/colemak.lua.
-- Try it in a running session with :ColemakToggle.
vim.g.colemak_navigation = false

-- Treat .tex files without a preamble (such as thesis chapters) as LaTeX
vim.g.tex_flavor = 'latex'

vim.o.number = true
vim.o.relativenumber = true
vim.o.mouse = 'a'
vim.o.showmode = false -- The statusline shows it
vim.o.breakindent = true
vim.o.undofile = true
vim.o.ignorecase = true -- Case-insensitive search...
vim.o.smartcase = true -- ...unless the pattern has a capital letter
vim.o.signcolumn = 'yes'
vim.o.updatetime = 250
vim.o.timeoutlen = 300
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.list = true
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }
vim.o.inccommand = 'split'
vim.o.cursorline = true
vim.o.scrolloff = 10
vim.o.confirm = true -- Ask about unsaved changes instead of failing
vim.o.autoread = true -- Reload files changed by other programs (see autocmds.lua)

-- Show the completion menu without preselecting an entry
vim.o.completeopt = 'menuone,noselect,popup,fuzzy'

-- Share the system clipboard. Scheduled because it can slow startup.
vim.schedule(function()
  vim.o.clipboard = 'unnamedplus'
end)

vim.diagnostic.config {
  severity_sort = true,
  float = { border = 'rounded', source = 'if_many' },
  underline = true,
  virtual_text = { source = 'if_many', spacing = 2 },
  -- Show the full message after jumping with [d, ]d, <leader>dn or <leader>dp
  jump = {
    on_jump = function(_, bufnr)
      vim.diagnostic.open_float { bufnr = bufnr, scope = 'cursor', focus = false }
    end,
  },
}
