-- Formatting happens only on request, so reviewed diffs stay free of
-- unrelated changes. To format some filetypes on save, add to setup():
--
--   format_on_save = function(bufnr)
--     local enabled = { python = true }
--     return enabled[vim.bo[bufnr].filetype] and { timeout_ms = 1000 } or nil
--   end,

local conform = require 'conform'

local prettier = { 'prettier' }

conform.setup {
  default_format_opts = { lsp_format = 'fallback' },
  formatters_by_ft = {
    python = { 'ruff_format' },
    lua = { 'stylua' },
    sh = { 'shfmt' },
    bash = { 'shfmt' },
    go = { 'gofmt' },
    css = prettier,
    html = prettier,
    javascript = prettier,
    javascriptreact = prettier,
    json = prettier,
    markdown = prettier,
    typescript = prettier,
    typescriptreact = prettier,
    yaml = prettier,
  },
  formatters = {
    -- Only in projects with their own Prettier configuration
    prettier = { require_cwd = true },
  },
}

-- With a selection, only the selected lines change
vim.keymap.set({ 'n', 'x' }, '<leader>f', function()
  conform.format { async = true }
end, { desc = 'Format buffer or selection' })
