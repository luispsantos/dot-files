-- Optional Colemak-DH movement: r/s/f/t become left/down/up/right.
--
-- This is a swap, so no command is lost: the displaced keys move to h/j/k/l.
--
--   key   becomes          key   becomes
--   r     h (left)         h     r (replace character)
--   s     j (down)         j     s (substitute character)
--   f     k (up)           k     f (find character)
--   t     l (right)        l     t (till character)
--
-- Capitals (R S F T H J K L) and two-key commands (gr, zt, it, ...) are
-- unchanged, as is Ctrl-h/j/k/l between panes. Buffers with their own
-- single-key mappings, such as Neo-tree, keep those.

local M = {}

local swap = { r = 'h', s = 'j', f = 'k', t = 'l', h = 'r', j = 's', k = 'f', l = 't' }
local modes = { 'n', 'x', 'o' }

M.enabled = false

---@param enable boolean
function M.set(enable)
  if enable == M.enabled then
    return
  end
  for lhs, rhs in pairs(swap) do
    if enable then
      vim.keymap.set(modes, lhs, rhs, { desc = 'Colemak-DH: ' .. rhs })
    else
      vim.keymap.del(modes, lhs)
    end
  end
  M.enabled = enable
end

vim.api.nvim_create_user_command('ColemakToggle', function()
  M.set(not M.enabled)
  vim.notify('Colemak-DH navigation ' .. (M.enabled and 'on' or 'off'))
end, { desc = 'Toggle r/s/f/t movement for this session' })

return M
