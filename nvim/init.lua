-- Neovim configuration: a companion to external coding agents.
-- Derived from kickstart.nvim (MIT, see LICENSE.md at the repository root).
-- Keys, updates and maintenance: nvim/README.md

vim.loader.enable()

-- Core settings. Order matters: leader keys must be set before any mapping.
require 'config.options'
require 'config.keymaps'
require 'config.autocmds'

-- Installs and loads every plugin. Nothing below works without it.
require 'config.plugins'

-- One file per concern. To drop a feature, remove its line here and its
-- entries in lua/config/plugins.lua.
require 'plugins.ui'
require 'plugins.navigation'
require 'plugins.neo-tree'
require 'plugins.search'
require 'plugins.git'
require 'plugins.treesitter'
require 'plugins.lsp'
require 'plugins.format'
