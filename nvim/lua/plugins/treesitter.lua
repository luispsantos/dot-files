-- Syntax highlighting and indentation. Each nvim-treesitter revision fixes the
-- parser revisions it builds, so pinning the plugin pins the parsers too.

local M = {}

M.parsers = {
  'bash',
  'c',
  'diff',
  'go',
  'html',
  'javascript',
  'json',
  'kotlin',
  'latex',
  'lua',
  'luadoc',
  'markdown',
  'markdown_inline',
  'python',
  'query',
  'sql',
  'toml',
  'tsx',
  'typescript',
  'vim',
  'vimdoc',
  'yaml',
}

---@return string[]
function M.missing()
  local installed = require('nvim-treesitter').get_installed 'parsers'
  return vim
    .iter(M.parsers)
    :filter(function(parser)
      return not vim.tbl_contains(installed, parser)
    end)
    :totable()
end

-- Parsers are compiled locally, which needs the tree-sitter CLI. Without it,
-- files fall back to regex highlighting; `:checkhealth config` reports it.
if vim.fn.executable 'tree-sitter' == 1 then
  local missing = M.missing()
  if #missing > 0 then
    require('nvim-treesitter').install(missing)
  end
end

vim.api.nvim_create_autocmd('FileType', {
  desc = 'Start Treesitter where a parser is available',
  group = vim.api.nvim_create_augroup('user-treesitter', { clear = true }),
  callback = function(ev)
    local language = vim.treesitter.language.get_lang(ev.match)
    if not language or not vim.treesitter.language.add(language) then
      return
    end
    vim.treesitter.start(ev.buf, language)
    if vim.treesitter.query.get(language, 'indents') then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})

return M
