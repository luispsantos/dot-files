local group = vim.api.nvim_create_augroup('user-config', { clear = true })

vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight copied text',
  group = group,
  callback = function()
    vim.hl.hl_op()
  end,
})

-- Neovim already watches open files and reloads them when another program
-- (Claude Code, Codex, git) changes them. This is a fallback for any change
-- the watcher misses. Buffers with unsaved edits are never overwritten:
-- Neovim warns and keeps them. Inside tmux, FocusGained needs
-- `set -g focus-events on`.
vim.api.nvim_create_autocmd({ 'FocusGained', 'BufEnter', 'CursorHold', 'CursorHoldI' }, {
  desc = 'Reload files changed on disk',
  group = group,
  callback = function()
    if vim.fn.mode() ~= 'c' and vim.bo.buftype == '' then
      vim.cmd.checktime()
    end
  end,
})

-- When saves follow each other quickly, the watcher can miss one that arrives
-- right after a reload (tests/nvim.sh reproduces this). Look once more half a
-- second later.
vim.api.nvim_create_autocmd('FileChangedShellPost', {
  desc = 'Check again shortly after an external change',
  group = group,
  callback = function(ev)
    vim.defer_fn(function()
      if vim.api.nvim_buf_is_loaded(ev.buf) then
        pcall(vim.cmd.checktime, ev.buf)
      end
    end, 500)
  end,
})

vim.api.nvim_create_autocmd('FileType', {
  desc = 'Go uses tabs, shown four columns wide',
  group = group,
  pattern = 'go',
  callback = function()
    vim.bo.tabstop = 4
    vim.bo.shiftwidth = 4
    vim.bo.softtabstop = 4
    vim.bo.expandtab = false
  end,
})
