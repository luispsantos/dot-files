# Neovim configuration

A small editor setup for reading code, reviewing changes made by coding agents
and occasional manual work. Needs Neovim 0.13 or later.

Derived from [kickstart.nvim](https://github.com/nvim-lua/kickstart.nvim)
(MIT; see [`LICENSE.md`](../LICENSE.md)), originally revision `38f4744`, with
later changes adapted from `f1c6c9f`.

## Layout

| Path | Contents |
|---|---|
| `init.lua` | Loads everything, in order |
| `lua/config/` | Options, keys, autocommands, plugin list, `:checkhealth config` |
| `lua/plugins/` | One file per concern: UI, navigation, search, Git, Treesitter, LSP, formatting |
| `nvim-pack-lock.json` | Exact plugin revisions |

To remove a plugin, delete its line in `lua/config/plugins.lua` and its setup in
`lua/plugins/`, restart, then run `:packdel <name>`.

## Tools

Core tools come from the repository's `Brewfile`. Separately:

```bash
xcode-select --install                     # compiler and make, if missing
uv tool install basedpyright==1.39.10       # Python language server
```

basedpyright is installed with uv because the Homebrew formula also installs
Node. The version is explicit so that machines match; raise it deliberately.

Everything else is optional and used only when installed: `lua-language-server`,
`stylua`, `gopls`, `bash-language-server`, `shfmt`, `texlab`, `prettier`.
`:checkhealth config` shows what was found.

**Python environments.** An activated environment is used first, then the nearest
`.venv` at or above the project root, which is where uv puts it. Settings in the
project's `pyproject.toml` or `pyrightconfig.json` take precedence.

## Keys

Leader is Space. Press it and wait to see what is available.

| Keys | Action |
|---|---|
| **Files** | |
| `<leader>sf` / `sg` / `s.` | Find files / text / recent files |
| `<leader>sw` or `<leader>*` | Find word or selection |
| `<leader>/` / `s/` | Search this buffer / open files |
| `<leader><leader>` | Open buffers |
| `<leader>sr` / `sd` / `sc` / `sk` / `sh` / `sn` / `ss` | Resume / diagnostics / commands / keys / help / config / all pickers |
| `\` | File explorer, open and close |
| **Harpoon** | |
| `F1`–`F4` | Go to pinned file |
| `Ctrl-e` | Pinned files menu |
| `<leader>ha` / `hr` / `hR` / `hc` | Pin / unpin / unpin by number / clear |
| `<leader>hp` / `hn` | Previous / next pinned file |
| **Review** | |
| `<leader>gv` / `gx` | Review all changes / close |
| `<leader>gf` / `hh` | File history / repository history |
| `]c` / `[c` | Next / previous change |
| `<leader>gp` / `gi` | Preview hunk / inline |
| `<leader>gs` / `gr` | Stage / reset hunk or selection |
| `<leader>gS` / `gR` | Stage / reset file |
| `<leader>gq` | All hunks in the quickfix list |
| `<leader>gb` / `gd` / `gD` | Blame / diff with index / with last commit |
| `<leader>tb` / `tw` | Toggle inline blame / word diff |
| **Code** | |
| `gd` / `gD` / `gI` / `<leader>D` | Definition / declaration / implementation / type |
| `grr` | References |
| `<leader>rn` or `grn` | Rename |
| `<leader>ca` or `gra` | Code action |
| `<leader>ds` / `ws` | Document / workspace symbols |
| `<leader>dn` / `dp` / `dd` | Next / previous / show diagnostic |
| `<leader>dq` / `dl` or `q` | All diagnostics / this buffer's, as a list |
| `<leader>f` | Format buffer or selection |
| `<leader>j` | Format JSON with jq |
| `<leader>th` | Toggle inlay hints |
| **Editing** | |
| `gsa` / `gsd` / `gsr` | Add / delete / replace surroundings (`gsaiw)`, `gsd'`) |
| `Tab` / `Shift-Tab` / `Enter` | Choose / choose back / accept completion |
| `Ctrl-Space` / `Ctrl-x Ctrl-f` | Open completion / complete a path |
| **Windows** | |
| `Ctrl-h/j/k/l` / `Ctrl-\` | Move between Neovim windows and tmux panes / previous |
| `Esc` | Clear search highlight and extra cursors |

### Colemak-DH movement

Off by default. `:ColemakToggle` tries it for one session;
`vim.g.colemak_navigation = true` in `lua/config/options.lua` makes it permanent.

It swaps keys, so nothing is lost: `r s f t` move left, down, up and right, while
`h j k l` become replace, substitute, find and till. `dt)` becomes `dl)`.
Capitals, `Ctrl-h/j/k/l` and the explorer's own keys do not change.

## Working beside coding agents

Files reload by themselves when another program changes them, and `u` steps back
through those reloads. If a buffer has unsaved edits, Neovim warns and keeps
them: `:e!` takes the version on disk, `:w!` keeps yours. Inside tmux this relies
on `set -g focus-events on`, which `tmux/tmux.conf` sets.

### Diff fallbacks

Diffview works but is no longer actively developed. Without it:

```bash
git -c difftool.nvim.cmd='nvim -c "packadd nvim.difftool" -c "DiffTool $LOCAL $REMOTE"' \
  difftool --dir-diff --tool=nvim --no-prompt
git diff | nvim -R -
```

## Formatting

Nothing is formatted on save, which keeps diffs free of unrelated changes.
`lua/plugins/format.lua` shows how to enable it for chosen filetypes. Python
import sorting is a Ruff code action (`<leader>ca`), not part of `<leader>f`.

## Plugin updates

Starting Neovim never updates plugins. `install.sh` copies the tracked lockfile
to `~/.config/nvim/nvim-pack-lock.json`; updates change only that copy.

**Update**

1. `:packupdate`, read the changes, then `:w` to accept or `:q` to cancel.
2. `:restart`, and use it for a while.
3. Record the result:

```bash
cd ~/Projects/dot-files
cp ~/.config/nvim/nvim-pack-lock.json nvim/nvim-pack-lock.json
bash tests/nvim.sh && git diff nvim/nvim-pack-lock.json
```

**Roll back** to the tracked versions:

```bash
cd ~/Projects/dot-files
cp nvim/nvim-pack-lock.json ~/.config/nvim/nvim-pack-lock.json
nvim +'packupdate ++offline ++lockfile'    # :w accepts
```

Treesitter parsers are compiled locally. Each nvim-treesitter revision names the
parser revisions it needs, and they are rebuilt whenever that plugin moves in
either direction. If highlighting misbehaves, run `:TSUpdate`.

## Removing the file explorer

Neo-tree is on trial. To remove it:

1. Delete `lua/plugins/neo-tree.lua` and its `require` in `init.lua`.
2. Delete `neo-tree.nvim` and `nui.nvim` from `lua/config/plugins.lua`.
3. Delete the explorer checks in `tests/nvim/spec.lua`.
4. Restart, run `:packdel neo-tree.nvim nui.nvim`, and record the lockfile as above.

`nvim some/directory` still opens Neovim's own listing.
