-- Checks run inside Neovim by tests/nvim.sh. SUITE selects one group.
-- Prints "PASS: ...", "FAIL: ..." or "SKIP: ..." lines.

local work = assert(vim.env.WORK)
local function out(kind, name, detail)
  io.stdout:write(('\n%s: %s%s\n'):format(kind, name, detail and (' (' .. tostring(detail):sub(1, 300) .. ')') or ''))
end
local function check(name, ok, detail)
  out(ok and 'PASS' or 'FAIL', name, not ok and detail or nil)
end
local function skip(name, reason)
  out('SKIP', name, reason)
end
local function wait(ms, fn)
  return (vim.wait(ms, fn, 20))
end
local function write(path, text)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  local f = assert(io.open(path, 'w'))
  f:write(text)
  f:close()
end
local function read(path)
  local f = assert(io.open(path))
  local text = f:read 'a'
  f:close()
  return text
end
local function lines(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf or 0, 0, -1, false), '\n')
end
local function keys(text)
  vim.api.nvim_feedkeys(vim.keycode(text), 'mtx', false)
end
local function has(tool)
  return vim.fn.executable(tool) == 1
end
local function git(...)
  local r = vim.system({ 'git', '-c', 'user.name=t', '-c', 'user.email=t@example.com', ... }, { cwd = work, text = true }):wait()
  assert(r.code == 0, r.stderr)
  return r.stdout
end

local suites = {}

function suites.keymaps()
  local expected = {
    '<F1>', '<F2>', '<F3>', '<F4>', '<C-e>', '<C-h>', '<C-j>', '<C-k>', '<C-l>', '<C-\\>', '\\',
    '<leader>ha', '<leader>hr', '<leader>hR', '<leader>hp', '<leader>hn', '<leader>hc', '<leader>hh',
    '<leader>f', '<leader>j', '<leader>q', '<leader>sf', '<leader>sg', '<leader>sw', '<leader>*', '<leader>/',
    '<leader><leader>', '<leader>dn', '<leader>dp', '<leader>dd', '<leader>dq', '<leader>dl',
    '<leader>gv', '<leader>gf', '<leader>gx', '<leader>gq',
  }
  local missing = vim.iter(expected):filter(function(k) return vim.fn.maparg(k, 'n') == '' end):totable()
  check('documented keys are mapped', #missing == 0, table.concat(missing, ' '))

  local native = {}
  for _, mode in ipairs { 'n', 'x', 'o' } do
    for _, key in ipairs { 'r', 's', 'f', 't', 'h', 'j', 'k', 'l', 'R', 'S', 'F', 'T' } do
      if vim.fn.maparg(key, mode) ~= '' then native[#native + 1] = mode .. key end
    end
  end
  check('native r/s/f/t and h/j/k/l are untouched', #native == 0, table.concat(native, ' '))

  -- A mapping that is also the start of a longer one waits for 'timeoutlen'
  write(work .. '/keys.txt', 'x\n')
  vim.cmd.edit(work .. '/keys.txt')
  local clashes = {}
  for _, mode in ipairs { 'n', 'x' } do
    local seen = vim.list_extend(vim.api.nvim_get_keymap(mode), vim.api.nvim_buf_get_keymap(0, mode))
    for _, a in ipairs(seen) do
      for _, b in ipairs(seen) do
        if a.lhs ~= b.lhs and vim.startswith(a.lhs, ' ') and vim.startswith(b.lhs, a.lhs) then
          clashes[#clashes + 1] = mode .. a.lhs .. '<' .. b.lhs
        end
      end
    end
  end
  check('no leader key hides a longer one', #clashes == 0, table.concat(clashes, ', '))

  local colemak = require 'config.colemak'
  local function run(k)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'abcabc', 'second' })
    vim.api.nvim_win_set_cursor(0, { 1, 1 })
    keys(k)
    return vim.api.nvim_win_get_cursor(0), vim.api.nvim_get_current_line()
  end
  colemak.set(true)
  local right, down = run 't', run 's'
  check('Colemak: t moves right, s moves down', right[2] == 2 and down[1] == 2)
  check('Colemak: r moves left', run('r')[2] == 0)
  local _, replaced = run 'hX'
  check('Colemak: h replaces a character', replaced == 'aXcabc', replaced)
  local _, found = run 'dkb'
  check('Colemak: k finds, also after an operator', found == 'ac', found)
  colemak.set(false)
  check('Colemak: switching off restores native keys', vim.fn.maparg('r', 'n') == '' and vim.fn.maparg('h', 'n') == '')
  vim.cmd.bwipeout { bang = true }
end

function suites.editing()
  check('system clipboard', wait(1000, function() return vim.o.clipboard == 'unnamedplus' end))
  check('persistent undo', vim.o.undofile)
  check('relative numbers', vim.o.relativenumber)
  check('smart-case search', vim.o.ignorecase and vim.o.smartcase)
  check('colorscheme', vim.g.colors_name == 'tokyonight-night', vim.g.colors_name)

  write(work .. '/doc.md', '# Title\n\n```python\nprint(1)\n```\n\n```lua\nlocal x = 1\n```\n')
  vim.cmd.edit(work .. '/doc.md')
  local buf = vim.api.nvim_get_current_buf()
  local ok, err = pcall(function() vim.treesitter.get_parser(buf):parse(true) end)
  check('Markdown with code fences parses', ok, err)
  check('Markdown is highlighted', vim.treesitter.highlighter.active[buf] ~= nil)
  -- The Lua parser ships with Neovim; the others need the tree-sitter CLI
  check('code fences are highlighted', vim.treesitter.get_parser(buf):children().lua ~= nil)

  if has 'tree-sitter' then
    local samples = { py = 'x = 1', lua = 'x = 1', sh = 'x=1', json = '{}', yaml = 'a: 1', kt = 'val x = 1', js = 'let x = 1', ts = 'let x = 1', go = 'package a', sql = 'select 1;', tex = '\\section{a}' }
    local plain = {}
    for ext, text in pairs(samples) do
      write(work .. '/s.' .. ext, text .. '\n')
      vim.cmd.edit(work .. '/s.' .. ext)
      if not vim.treesitter.highlighter.active[vim.api.nvim_get_current_buf()] then plain[#plain + 1] = ext end
    end
    check('all configured languages are highlighted', #plain == 0, table.concat(plain, ' '))
  else
    skip('all configured languages are highlighted', 'tree-sitter CLI not installed')
  end

  local savers = vim.iter(vim.api.nvim_get_autocmds { event = 'BufWritePre' }):map(function(a) return a.group_name or '?' end):filter(function(n) return not n:match '^nvim' end):totable()
  check('no plugin hooks into saving', #savers == 0, table.concat(savers, ' '))
  local ugly = 'x=1\ny   =   2\nz=3\n'
  write(work .. '/fmt.py', ugly)
  vim.cmd.edit(work .. '/fmt.py')
  vim.cmd 'write!'
  check('saving does not reformat', read(work .. '/fmt.py') == ugly)
  if has 'ruff' then
    vim.api.nvim_win_set_cursor(0, { 2, 0 })
    keys 'V<leader>f'
    check('<leader>f formats only the selection', wait(4000, function() return lines() == 'x=1\ny = 2\nz=3' end), lines())
    keys '<Esc><leader>f'
    check('<leader>f formats the buffer', wait(4000, function() return lines() == 'x = 1\ny = 2\nz = 3' end), lines())
  else
    skip('<leader>f formatting', 'ruff not installed')
  end
  write(work .. '/s.kt', 'val x=1\n')
  vim.cmd.edit(work .. '/s.kt')
  check('a missing formatter is not an error', (pcall(keys, '<leader>f')) and lines() == 'val x=1')

  vim.api.nvim_buf_set_lines(0, 0, -1, false, { '{"a":1}' })
  if has 'jq' then
    keys '<leader>j'
    check('<leader>j formats JSON', lines() == '{\n  "a": 1\n}', lines())
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { '{broken' })
    pcall(keys, '<leader>j')
    check('<leader>j keeps invalid JSON', lines() == '{broken', lines())
  else
    skip('<leader>j', 'jq not installed')
  end
end

function suites.languages()
  if not (has 'basedpyright-langserver' and has 'ruff' and has 'uv') then
    return skip('Python tooling', 'needs basedpyright, ruff and uv')
  end
  -- A package only this project's .venv can see: an installed library, without network access
  local root = work .. '/app'
  write(root .. '/pyproject.toml', '[project]\nname = "app"\nversion = "0"\nrequires-python = ">=3.9"\n')
  local r = vim.system({ 'uv', 'venv', '--offline', '--no-config', root .. '/.venv' }, { text = true }):wait()
  if r.code ~= 0 then
    return skip('Python tooling', 'uv venv failed: ' .. r.stderr)
  end
  local site = vim.fn.glob(root .. '/.venv/lib/python*/site-packages')
  write(site .. '/onlyhere/__init__.py', 'def greet(name: str) -> str:\n    return name\n')
  write(root .. '/src/main.py', 'import os\nimport not_installed\nfrom onlyhere import greet\n\ngreet(1)\n')
  vim.cmd.edit(root .. '/src/main.py')
  local buf = vim.api.nvim_get_current_buf()
  local function codes()
    return vim.iter(vim.diagnostic.get(buf)):map(function(d) return d.code end):totable()
  end
  check('basedpyright and ruff attach', wait(10000, function() return #vim.lsp.get_clients { bufnr = buf } == 2 end))
  check('Python type errors are reported', wait(20000, function() return vim.tbl_contains(codes(), 'reportArgumentType') end), vim.inspect(codes()))
  check('ruff reports unused imports', wait(5000, function() return vim.tbl_contains(codes(), 'F401') end))
  local missing = vim.iter(vim.diagnostic.get(buf)):filter(function(d) return d.code == 'reportMissingImports' end):totable()
  check('project .venv is used, unknown imports are flagged', #missing == 1 and missing[1].lnum == 1, vim.inspect(missing))

  local function ask(method, line, col)
    local client = vim.lsp.get_clients({ bufnr = buf, name = 'basedpyright' })[1]
    local reply = client:request_sync(method, {
      textDocument = { uri = vim.uri.from_buf(buf) },
      position = { line = line, character = col },
      context = { includeDeclaration = true },
    }, 8000, buf)
    return reply and reply.result or {}
  end
  check('go to definition reaches the .venv', vim.inspect(ask('textDocument/definition', 4, 1)):match 'onlyhere' ~= nil)
  check('references', #ask('textDocument/references', 4, 1) >= 2)
  vim.api.nvim_buf_set_lines(buf, -1, -1, false, { 'os.getc' })
  vim.wait(300)
  local items = ask('textDocument/completion', 5, 7)
  check('completion', vim.iter(items.items or items):any(function(i) return i.label == 'getcwd' end))
  vim.cmd 'silent! %bwipeout!'

  if has 'lua-language-server' then
    write(work .. '/lua/.git/HEAD', '')
    write(work .. '/lua/x.lua', 'local a = vim.api.nvim_get_current_buf()\nprint(a, undefined_name)\n')
    vim.cmd.edit(work .. '/lua/x.lua')
    wait(15000, function() return #vim.diagnostic.get(0) > 0 end)
    local found = vim.iter(vim.diagnostic.get(0)):map(function(d) return d.message end):totable()
    check('Lua diagnostics know the vim API', #found == 1 and found[1]:match 'undefined_name' ~= nil, vim.inspect(found))
  else
    skip('Lua language server', 'lua-language-server not installed')
  end
end

function suites.git()
  git 'init'
  write(work .. '/a.txt', 'one\ntwo\nthree\nfour\nfive\nsix\nseven\neight\n')
  write(work .. '/b.txt', 'b\n')
  git('add', '.')
  git('commit', '-qm', 'first')
  write(work .. '/a.txt', 'ONE\ntwo\nthree\nfour\nfive\nsix\nseven\nEIGHT\n')
  write(work .. '/b.txt', 'B\n')
  vim.cmd.cd(work)
  vim.cmd.edit 'a.txt'
  local gs = require 'gitsigns'
  check('hunks are detected', wait(5000, function() return #(gs.get_hunks() or {}) == 2 end))
  vim.api.nvim_win_set_cursor(0, { 2, 0 })
  keys ']c'
  check(']c goes to the next hunk', wait(2000, function() return vim.fn.line '.' == 8 end), vim.fn.line '.')
  local wins = #vim.api.nvim_list_wins()
  keys '<leader>gp'
  check('<leader>gp previews a hunk', wait(2000, function() return #vim.api.nvim_list_wins() > wins end))
  vim.cmd 'silent! fclose!'
  keys '<leader>gs'
  check('<leader>gs stages only that hunk', wait(3000, function()
    local d = git('diff', '--cached')
    return d:match 'EIGHT' ~= nil and d:match 'ONE' == nil
  end))
  vim.api.nvim_win_set_cursor(0, { 4, 0 })
  vim.api.nvim_exec_autocmds('CursorMoved', { buf = 0 })
  check('inline blame shows the commit', wait(5000, function()
    return (vim.b.gitsigns_blame_line or ''):match 'first • %d%d%-%d%d%-%d%d%d%d' ~= nil
  end), vim.b.gitsigns_blame_line)
  keys '<leader>gq'
  check('<leader>gq lists hunks from every file', wait(5000, function()
    local names = {}
    for _, item in ipairs(vim.fn.getqflist()) do names[vim.fs.basename(vim.api.nvim_buf_get_name(item.bufnr))] = true end
    return names['a.txt'] and names['b.txt']
  end))
  vim.cmd 'silent! cclose | silent! only'
  for _, case in ipairs { { '<leader>gv', 'DiffviewFiles' }, { '<leader>hh', 'DiffviewFileHistory' } } do
    keys(case[1])
    check(case[1] .. ' opens ' .. case[2], wait(6000, function()
      return vim.iter(vim.api.nvim_list_bufs()):any(function(b) return vim.bo[b].filetype == case[2] end)
    end))
    vim.wait(500)
    keys '<leader>gx'
    wait(2000, function() return #vim.api.nvim_list_tabpages() == 1 end)
  end
  vim.cmd.packadd 'nvim.difftool'
  check('native DiffTool fallback is available', vim.fn.exists ':DiffTool' == 2)
end

function suites.navigation()
  for i = 1, 4 do write(('%s/f%d.txt'):format(work, i), 'needle' .. i .. '\n') end
  vim.cmd.cd(work)
  for i = 1, 4 do
    vim.cmd.edit(('f%d.txt'):format(i))
    keys '<leader>ha'
  end
  local hit = vim.iter({ 1, 2, 3, 4 }):filter(function(i)
    keys('<F' .. i .. '>')
    return vim.fn.expand '%:t' == ('f%d.txt'):format(i)
  end):totable()
  check('F1-F4 open the pinned files', #hit == 4, vim.inspect(hit))

  local function picker(lhs, text, want)
    keys(lhs)
    local state = require 'telescope.actions.state'
    local ok = wait(3000, function() return vim.bo.filetype == 'TelescopePrompt' end)
    if not ok then return false end
    local prompt = state.get_current_picker(vim.api.nvim_get_current_buf())
    prompt:set_prompt(text)
    ok = wait(5000, function()
      local entry = state.get_selected_entry()
      return entry ~= nil and vim.inspect(entry.filename or entry[1] or entry.value):match(want) ~= nil and prompt.manager:num_results() == 1
    end)
    require('telescope.actions').close(prompt.prompt_bufnr)
    vim.cmd.stopinsert()
    return ok
  end
  if has 'rg' then
    check('<leader>sf finds files', picker('<leader>sf', 'f3', 'f3.txt'))
    check('<leader>sg finds text', picker('<leader>sg', 'needle2', 'f2.txt'))
  else
    skip('Telescope search', 'ripgrep not installed')
  end
  check('compiled fzf matcher is loaded', require('telescope').extensions.fzf ~= nil and pcall(require, 'fzf_lib'))

  write(work .. '/.hidden', 'x\n')
  write(work .. '/__pycache__/x', 'x\n')
  keys '<F1>'
  keys '\\'
  local function tree()
    return vim.iter(vim.api.nvim_list_wins()):find(function(w) return vim.bo[vim.api.nvim_win_get_buf(w)].filetype == 'neo-tree' end)
  end
  check('\\ opens the file explorer', wait(5000, function() return tree() ~= nil and lines(vim.api.nvim_win_get_buf(tree())):match 'f1.txt' ~= nil end))
  local shown = tree() and lines(vim.api.nvim_win_get_buf(tree())) or ''
  check('explorer shows dotfiles, hides caches', shown:match '%.hidden' ~= nil and shown:match '__pycache__' == nil, shown)
  if tree() then vim.api.nvim_set_current_win(tree()) end
  keys '\\'
  check('\\ closes the file explorer', wait(3000, function() return tree() == nil end))
end

function suites.external()
  local function atomic(path, text)
    write(path .. '.tmp', text)
    assert(vim.uv.fs_rename(path .. '.tmp', path))
  end
  local function open(name)
    local path = work .. '/' .. name
    write(path, 'v0\n')
    vim.cmd.edit(path)
    vim.wait(200)
    return path, vim.api.nvim_get_current_buf()
  end
  for name, save in pairs { ['in-place writes'] = write, ['atomic replacements'] = atomic } do
    local path, buf = open(name:gsub('%W', ''))
    local seen = 0
    for i = 1, 5 do
      save(path, 'v' .. i .. '\n')
      if wait(3000, function() return lines(buf) == 'v' .. i end) then seen = seen + 1 end
    end
    check('five ' .. name .. ' reload', seen == 5, seen .. '/5')
    vim.cmd.undo()
    check('undo steps back past a reload, ' .. name, lines(buf) == 'v4', lines(buf))
  end

  -- A separate process, like a coding agent, saving in quick succession
  local path, buf = open 'agent.txt'
  local script = 'for i in 1 2 3 4 5 6; do echo v$i > "$F"; sleep 0.09; echo w$i > "$F.tmp"; mv "$F.tmp" "$F"; sleep 0.2; done'
  vim.system({ 'sh', '-c', script }, { env = { F = path } })
  check('rapid edits by another process end up on screen', wait(6000, function() return lines(buf) == 'w6' end), lines(buf))

  path, buf = open 'unfocused.txt'
  vim.cmd.edit(work .. '/elsewhere.txt')
  write(path, 'changed\n')
  check('a buffer in the background reloads', wait(3000, function() return lines(buf) == 'changed' end), lines(buf))

  path, buf = open 'unsaved.txt'
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'my edit' })
  write(path, 'agent edit\n')
  vim.wait(800)
  pcall(vim.cmd.checktime)
  check('unsaved edits are kept', lines(buf) == 'my edit' and vim.bo[buf].modified, lines(buf))
  check('the agent version stays on disk', read(path) == 'agent edit\n')
  vim.bo[buf].modified = false

  path, buf = open 'deleted.txt'
  os.remove(path)
  vim.wait(800)
  pcall(vim.cmd.checktime)
  check('text survives external deletion', lines(buf) == 'v0', lines(buf))
  write(path, 'recreated\n')
  check('a recreated file reloads', wait(1500, function() pcall(vim.cmd.checktime) return lines(buf) == 'recreated' end), lines(buf))

  path, buf = open 'renamed.txt'
  assert(vim.uv.fs_rename(path, path .. '.new'))
  vim.wait(800)
  pcall(vim.cmd.checktime)
  check('text survives external rename', lines(buf) == 'v0' and vim.api.nvim_buf_get_name(buf):match 'renamed.txt$' ~= nil)
end

vim.schedule(function()
  local startup = vim.trim(vim.fn.execute 'messages')
  local ok, err = xpcall(function()
    check(vim.env.SUITE .. ': no startup messages', startup == '', startup)
    suites[vim.env.SUITE]()
  end, debug.traceback)
  check(vim.env.SUITE .. ': suite completed', ok, err)
  vim.cmd 'qall!'
end)
