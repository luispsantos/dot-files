-- Language servers, using Neovim's own client. nvim-lspconfig supplies the
-- default command, filetypes and root markers for each server.
--
-- A server is enabled only when its executable is installed, so nothing here
-- is mandatory. `:checkhealth config` shows what was found.

-- Find the project's interpreter: an activated environment, else the nearest
-- .venv at or above the project root (uv workspaces keep it at the top).
---@param root? string
---@return string?
local function project_python(root)
  local active = vim.env.VIRTUAL_ENV
  local dir = active or (root and vim.fs.find('.venv', { path = root, upward = true, type = 'directory' })[1])
  local python = dir and vim.fs.joinpath(dir, 'bin', 'python')
  return python and vim.uv.fs_stat(python) and python or nil
end

vim.lsp.config('basedpyright', {
  before_init = function(_, config)
    local python = project_python(config.root_dir)
    if python then
      config.settings = vim.tbl_deep_extend('force', config.settings or {}, { python = { pythonPath = python } })
    end
  end,
  -- Defaults only: a project's own pyproject.toml or pyrightconfig.json wins
  settings = {
    basedpyright = {
      disableOrganizeImports = true, -- Ruff does this
      analysis = {
        typeCheckingMode = 'basic',
        autoImportCompletions = true,
        autoSearchPaths = true,
        useLibraryCodeForTypes = true,
        diagnosticSeverityOverrides = {
          reportUnusedVariable = 'none', -- Ruff reports these
          reportMissingModuleSource = 'none',
        },
      },
    },
  },
})

vim.lsp.config('ruff', {
  -- Use the same position encoding as basedpyright; mixing them misplaces edits
  capabilities = { general = { positionEncodings = { 'utf-16' } } },
  on_attach = function(client)
    client.server_capabilities.hoverProvider = false -- basedpyright's is better
  end,
})

-- Settings for editing this configuration. Projects with a .luarc.json use it.
vim.lsp.config('lua_ls', {
  on_init = function(client)
    local root = client.workspace_folders and client.workspace_folders[1].name
    if root and (vim.uv.fs_stat(root .. '/.luarc.json') or vim.uv.fs_stat(root .. '/.luarc.jsonc')) then
      return
    end
    client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua or {}, {
      runtime = { version = 'LuaJIT', path = { 'lua/?.lua', 'lua/?/init.lua' } },
      workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
    })
  end,
  settings = { Lua = { format = { enable = false } } }, -- stylua does this
})

vim.lsp.config('gopls', {
  settings = {
    gopls = {
      analyses = { unusedparams = true, shadow = true },
      staticcheck = true,
      completeUnimported = true,
      usePlaceholders = true,
    },
  },
})

local servers = {
  basedpyright = 'basedpyright-langserver',
  ruff = 'ruff',
  lua_ls = 'lua-language-server',
  gopls = 'gopls',
  bashls = 'bash-language-server',
  texlab = 'texlab',
}
for name, executable in pairs(servers) do
  if vim.fn.executable(executable) == 1 then
    vim.lsp.enable(name)
  end
end

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('user-lsp', { clear = true }),
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    local builtin = require 'telescope.builtin'
    local function map(lhs, rhs, desc, mode)
      vim.keymap.set(mode or 'n', lhs, rhs, { buf = ev.buf, desc = 'LSP: ' .. desc })
    end

    -- Neovim's default keys, using Telescope where a list is useful.
    -- grn (rename) and gra (code action) are built in.
    map('grr', builtin.lsp_references, 'references')
    map('gri', builtin.lsp_implementations, 'implementations')
    map('grt', builtin.lsp_type_definitions, 'type definition')
    map('gO', builtin.lsp_document_symbols, 'document symbols')

    map('gd', builtin.lsp_definitions, 'definition')
    map('gD', vim.lsp.buf.declaration, 'declaration')
    map('gI', builtin.lsp_implementations, 'implementations')
    map('<leader>D', builtin.lsp_type_definitions, 'type definition')
    map('<leader>ds', builtin.lsp_document_symbols, 'document symbols')
    map('<leader>ws', builtin.lsp_dynamic_workspace_symbols, 'workspace symbols')
    map('<leader>rn', vim.lsp.buf.rename, 'rename')
    map('<leader>ca', vim.lsp.buf.code_action, 'code action', { 'n', 'x' })

    if client:supports_method('textDocument/inlayHint', ev.buf) then
      map('<leader>th', function()
        vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = ev.buf }, { bufnr = ev.buf })
      end, 'toggle inlay hints')
    end

    if client:supports_method('textDocument/documentHighlight', ev.buf) then
      local highlight = vim.api.nvim_create_augroup('user-lsp-highlight', { clear = false })
      vim.api.nvim_clear_autocmds { group = highlight, buf = ev.buf }
      vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
        group = highlight,
        buf = ev.buf,
        callback = vim.lsp.buf.document_highlight,
      })
      vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, {
        group = highlight,
        buf = ev.buf,
        callback = vim.lsp.buf.clear_references,
      })
    end

    -- Complete while typing, not only after trigger characters such as "."
    if client:supports_method('textDocument/completion', ev.buf) then
      local provider = client.server_capabilities.completionProvider
      if provider then
        local triggers = vim.split('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_', '')
        provider.triggerCharacters = vim.list.unique(vim.list_extend(triggers, provider.triggerCharacters or {}))
      end
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
  end,
})

vim.api.nvim_create_autocmd('LspDetach', {
  group = vim.api.nvim_create_augroup('user-lsp-detach', { clear = true }),
  callback = function(ev)
    for _, client in ipairs(vim.lsp.get_clients { bufnr = ev.buf }) do
      if client.id ~= ev.data.client_id and client:supports_method('textDocument/documentHighlight', ev.buf) then
        return
      end
    end
    pcall(vim.api.nvim_clear_autocmds, { group = 'user-lsp-highlight', buf = ev.buf })
  end,
})

-- Completion menu keys: Tab and Shift-Tab choose, Enter accepts the choice.
-- Enter inserts a line break when nothing is chosen.
local function menu_key(lhs, in_menu, direction)
  vim.keymap.set({ 'i', 's' }, lhs, function()
    if vim.fn.pumvisible() == 1 then
      return in_menu
    elseif vim.snippet.active { direction = direction } then
      return ('<Cmd>lua vim.snippet.jump(%d)<CR>'):format(direction)
    end
    return lhs
  end, { expr = true, desc = 'Next/previous completion or snippet field' })
end
menu_key('<Tab>', '<C-n>', 1)
menu_key('<S-Tab>', '<C-p>', -1)
vim.keymap.set('i', '<CR>', function()
  local chosen = vim.fn.pumvisible() == 1 and vim.fn.complete_info({ 'selected' }).selected ~= -1
  return chosen and '<C-y>' or '<CR>'
end, { expr = true, desc = 'Accept completion' })
vim.keymap.set('i', '<C-Space>', function()
  vim.lsp.completion.get()
end, { desc = 'Open completion menu' })
