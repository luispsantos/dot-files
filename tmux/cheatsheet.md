# Tmux Cheatsheet

## Key Commands

Start a new session

```shell
tmux new -s NewSession
```

Exit session

```shell
tmux detach
```

List sessions

```shell
tmux ls
```

Go back into session

```shell
tmux attach -t NewSession
```

Show all available options

```shell
tmux show-options -g
```

Show all available shortcuts

```shell
tmux list-keys
```

Show all available commands

```shell
tmux list-commands
```

Reload the configuration (or `Prefix + r`); sessions and programs keep running

```shell
tmux source-file ~/.config/tmux/tmux.conf
```

Avoid `tmux kill-server`: it ends every program in every session, including AI agents.
To close one session, use `tmux kill-session -t NewSession`.

Enable plugins

```shell
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

## Essential Shortcuts

- Prefix: `CTRL + <Space>`
- Create new tmux window: `Prefix + c`
- Navigate to window: `Prefix + number`
- Cycle through window: `Prefix + n/p`
- See all windows: `Prefix + w`
- Rename window: `Prefix + ,`
- Rename session: `Prefix + $`
- Explore sessions: `Prefix + S`
- Split side by side: `Prefix + v`; one above the other: `Prefix + s`
- Send `CTRL + <Space>` to the program, such as Neovim completion: `Prefix + CTRL + <Space>`
- New line in Claude Code and Codex: `Shift + Enter`
- Save sessions: `Prefix + CTRL + s`
- Detach: `Prefix + d`
- Restore session: `Prefix + CTRL + r`
- Install plugins: `Prefix + I`

## Copying

Enter copy mode with `Prefix + [`, or drag with the mouse.

- `v` starts a selection; `y` or `Enter` copies it to the macOS clipboard
- Double-click copies a word, triple-click a line
- After dragging, press `y` or `Enter` to copy

## Saving and restoring sessions

Layouts are saved every 15 minutes while you are attached. Restoring is always manual:

1. `Prefix + CTRL + r` brings back sessions, windows, folders and a few programs such as Neovim
2. AI agents are not restarted. In their panes, run `claude --resume` or `codex resume`

## Useful Snippets

Add this to you `.zshrc` to always work in a Tmux session:

```shell
# Always work in a tmux session if Tmux is installed
if which tmux 2>&1 >/dev/null; then
  if [ $TERM != "screen-256color" ] && [  $TERM != "screen" ]; then
    tmux attach -t default || tmux new -s default; exit
  fi
fi
```
