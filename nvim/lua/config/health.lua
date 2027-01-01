-- `:checkhealth config` lists the external tools this configuration can use.

local M = {}

local required = {
  { 'git', 'plugin installation and review' },
  { 'rg', 'text search (brew install ripgrep)' },
  { 'fd', 'faster file search (brew install fd)' },
  { 'make', 'telescope-fzf-native build (xcode-select --install)' },
  { 'cc', 'Treesitter parser builds (xcode-select --install)' },
  { 'tree-sitter', 'Treesitter parser builds (brew install tree-sitter-cli)' },
  { 'basedpyright-langserver', 'Python language server (uv tool install basedpyright)' },
  { 'ruff', 'Python linting and formatting (brew install ruff)' },
}

local optional = {
  { 'jq', '<leader>j' },
  { 'lua-language-server', 'Lua language server' },
  { 'stylua', 'Lua formatting' },
  { 'gopls', 'Go language server' },
  { 'bash-language-server', 'shell language server' },
  { 'shfmt', 'shell formatting' },
  { 'texlab', 'LaTeX language server' },
  { 'prettier', 'web and Markdown formatting, in projects that configure it' },
}

function M.check()
  vim.health.start 'Expected tools'
  for _, tool in ipairs(required) do
    local report = vim.fn.executable(tool[1]) == 1 and vim.health.ok or vim.health.warn
    report(('%s: %s'):format(tool[1], tool[2]))
  end

  vim.health.start 'Optional tools'
  for _, tool in ipairs(optional) do
    local found = vim.fn.executable(tool[1]) == 1
    vim.health.info(('%s: %s (%s)'):format(tool[1], tool[2], found and 'found' or 'not installed'))
  end

  vim.health.start 'Treesitter parsers'
  local missing = require('plugins.treesitter').missing()
  if #missing == 0 then
    vim.health.ok 'All configured parsers are installed'
  else
    vim.health.warn('Missing: ' .. table.concat(missing, ', '))
  end
end

return M
