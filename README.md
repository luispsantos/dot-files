# dot-files

Personal development environment for macOS (Apple Silicon). Managed with GNU Stow.

## What's tracked

| Package | Stow target | Contents |
|---|---|---|
| `nvim/` | `~/.config/nvim/` | Neovim config (kickstart.nvim base, native `vim.pack`) |
| `tmux/` | `~/.config/tmux/` | tmux config with tpm, catppuccin v2.1.3 |
| `zsh/` | `~/` | .zshrc, .zprofile, .zshenv, .p10k.zsh, .fzf-git.sh |
| `git/` | `~/` | .gitconfig.shared (optional; see Git configuration) |

**Not tracked**: `~/.gitconfig` (contains machine identity), SSH keys, API credentials,
iTerm2 plist, Keychain entries, `~/.config/` app directories (gh, claude, gcloud, etc.).

## Requirements

- macOS (Apple Silicon or Intel)
- Homebrew
- GNU Stow 2.4+ (`brew install stow`)
- Git

Install core dependencies first (separate from configuration deployment):

```bash
brew bundle install --file=Brewfile
```

Sign in to the App Store app first: the Brewfile also installs
[Amphetamine](#amphetamine-unattended-ai-sessions) from there.

## First-time setup (new machine)

```bash
# 1. Clone the repository
git clone git@github.com:luispsantos/dot-files.git ~/Projects/dot-files   # any location works

# 2. Preview — no changes made
bash ~/Projects/dot-files/install.sh --dry-run

# 3. Deploy
bash ~/Projects/dot-files/install.sh

# 4. Install tmux plugins (inside a tmux session)
#    Press: <prefix> I   (prefix = Ctrl+Space)

# 5. Launch Neovim
nvim   # installs the pinned plugins; run :checkhealth config to verify
```

## Selective installation

```bash
# Install only Neovim and tmux configs
bash ~/Projects/dot-files/install.sh nvim tmux

# Install only shell dotfiles
bash ~/Projects/dot-files/install.sh zsh

# Remove a component (preserves unmanaged files in target directory)
stow --dir=~/Projects/dot-files --target=~/.config/nvim --no-folding -D nvim
```

## Updating a config file

Stow creates symlinks, so editing through the symlink edits the source directly:

```bash
nvim ~/.config/nvim/init.lua    # edits ~/Projects/dot-files/nvim/init.lua
cd ~/Projects/dot-files && git add nvim/init.lua && git commit
```

## Rollback

If something goes wrong, the install script prints rollback instructions at the end.
Backups are stored at `~/.local/state/dotfiles-backup-<timestamp>/` with mode 700.

Manual rollback:

```bash
# Unstow a component
stow --dir=~/Projects/dot-files --target=~/.config/nvim --no-folding -D nvim

# Restore from backup (review MANIFEST first)
cat ~/.local/state/dotfiles-backup-<timestamp>/MANIFEST
# Then copy individual files back
```

## Machine-specific configuration

Create `~/.zprofile.local` (never committed) for local overrides:

```bash
cp ~/Projects/dot-files/zsh/.zprofile.local.example ~/.zprofile.local
nvim ~/.zprofile.local
```

This file is sourced at the end of every interactive shell and can contain:
- Work aliases with account IDs
- Service credentials loaded from Keychain
- Machine-specific PATH additions

## Git configuration

The `git/` package provides `~/.gitconfig.shared` (aliases, shared settings). It is
**not** installed by default to avoid overwriting your existing `~/.gitconfig`.

To opt in:

```bash
# Install the shared config
bash ~/Projects/dot-files/install.sh git

# Add to your existing ~/.gitconfig:
# [include]
#     path = ~/.gitconfig.shared
```

Your `~/.gitconfig` keeps: `[user]` name/email, SSH auth, any machine-specific overrides.

## Neovim notes

Needs Neovim 0.13 or later. Keys, tools and maintenance: [`nvim/README.md`](nvim/README.md).

- Plugins are managed by Neovim's built-in `vim.pack`
- `nvim/nvim-pack-lock.json` pins every plugin. `install.sh` deploys it as a regular copy,
  reports differences and never overwrites an existing one
- Python language server: `uv tool install basedpyright==1.39.10` (not in the Brewfile)
- Links left by files removed from the package are cleaned up on the next install;
  your own files are not touched

## tmux notes

- Plugin manager: tpm at `~/.tmux/plugins/tpm`
- Other plugins installed to `~/.config/tmux/plugins/` (via `TMUX_PLUGIN_MANAGER_PATH`)
- Catppuccin v2.1.3 (mocha flavour) — pinned
- `focus-events` is on so that Neovim notices files changed while it was in the background
- To reload config: `prefix + r`. Sessions keep running. Never use `tmux kill-server` for
  this: it ends every program, including AI agents
- `Ctrl-Space` is the prefix; press it twice to send it to the program in the pane
- Shift+Enter adds a line in Claude Code and Codex (`extended-keys` in `csi-u` format).
  After changing these options, detach, attach again and restart the program
- Scrollback is 100,000 lines per pane
- Windows running an AI agent are named after the project, e.g. `claude:dot-files`.
  `prefix + ,` sets a fixed name
- To install plugins: `prefix + I`
- Keys and copying: [`tmux/cheatsheet.md`](tmux/cheatsheet.md)

**Clipboard.** `y`, Enter and double-click in copy mode use `pbcopy` (`copy-command`).
Programs in a pane can neither set nor read the clipboard through tmux. `allow-passthrough`
stays on for Claude Code's desktop alerts, and it is a second route to the terminal: keep
iTerm2's "Applications in terminal may access clipboard" off (Settings → General →
Selection). Claude Code's `/terminal-setup` turns it on.

**Saved sessions.** tmux-resurrect saves layouts, folders and window names in
`~/.local/share/tmux/resurrect/`, outside this repository. Pane text is not saved.
Full command lines are, so never pass secrets as arguments. Restoring is manual
(`prefix + Ctrl-r`) and does not restart AI agents; continue a conversation with
`claude --resume` or `codex resume` in the project folder.

## Shell notes

- Theme: Powerlevel10k (lean style, no Nerd Font required)
- fzf-git.sh keybindings: `gbb` (branches), `gff` (files), `gt` (tags), `grr` (remotes), `gfh` (hashes)
- Alias `p` = git push, `py` = python
- `zsh-syntax-highlighting` is loaded last (required for correct ZLE widget wrapping)

## iTerm2

`iterm2/Default.json` is a sanitized copy of the Default profile. `install.sh` does not
deploy it; import it by hand:

1. Install the font: `brew bundle install --file=Brewfile`, or only
   `brew install --cask font-meslo-lg-nerd-font`. Restart iTerm2 afterwards.
2. iTerm2 → Settings → Profiles → Other Actions → Import JSON Profiles, and choose
   `iterm2/Default.json`.
3. Optional: Other Actions → Set as Default.

The font is MesloLGL Nerd Font Mono, Regular, 13 pt (`MesloLGLNFM-Regular 13`), with no
separate non-ASCII font. To check it: Settings → Profiles → Text.

The profile asks before closing a session while jobs are running, except for `rlogin`,
`ssh`, `slogin` and `telnet` (Session → Prompt before closing).
Session logging is off, and the locale is set to `en_US.UTF-8`.

**Not included**, because iTerm2 keeps these outside the profile. Set them by hand:

- Global key bindings, and pointer and trackpad actions
- Window arrangements and startup behaviour
- General, Appearance and Advanced settings, including theme and tab bar position
- AI settings, which are deliberately left out

### Updating the profile

1. Export with Other Actions → Save Profile as JSON. This keeps the value types.
   Copy the changed settings into `iterm2/Default.json` instead of replacing the file: the
   export has no `Profiles` list, which the import needs, and its `Guid` is the one of your
   own profile.
2. Remove any key containing `APIKey`, `AiTerm` or `OpenAI`, and check for passwords,
   host names and personal paths. Edit the JSON directly, without changing value types.
   Never commit the raw plist.
3. Check that no number has become text. This should print nothing:

   ```bash
   grep -nE '": "-?[0-9]+(\.[0-9]+)?"' iterm2/Default.json
   ```

**Do not build the JSON from `defaults read`.** It prints every value as text, so
`"Character Encoding": 4` becomes `"4"`. iTerm2 then reads the encoding as 0 instead of
UTF-8 and shows `Ã©` for `é`, even though `locale` looks correct. "Close Sessions On End"
breaks in the same way. If you need the command line, `defaults export` keeps the types.

## Amphetamine (unattended AI sessions)

[Amphetamine](https://apps.apple.com/app/id937984704) keeps the Mac awake while Claude Code
and Codex work in tmux and you follow them from your phone. Its settings are not tracked
here; set them by hand.

**Installing.** `brew bundle` installs it with `mas`, which cannot sign in for you:

- Sign in to the App Store app first. macOS may ask for your login password, and for
  Touch ID or your Apple Account password.
- If that fails, the other Brewfile entries are still installed and `brew bundle` ends with
  an error. Sign in and run it again, or get the app from the App Store.
- To leave it out: `HOMEBREW_BUNDLE_MAS_SKIP=937984704 brew bundle install --file=Brewfile`

**Recommended settings**

| Setting | Value | Why |
|---|---|---|
| Session duration | Indefinitely, or longer than the task | Agents stop when the Mac sleeps |
| Allow Display Sleep | On | The screen can turn off; agents keep running |
| Allow System To Sleep When Display is Closed | On | A closed Mac in a bag must not stay awake |
| End session if charge (%) is below | On, e.g. 20% | Protects the battery if power is lost |

Keep the lid open and the charger connected. Closing the lid puts the Mac to sleep and
pauses the agents. End the session when the work is done.

**Keeping the screen locked.** Locking does not stop programs, tmux or the network; sleeping
and logging out do.

1. Start the Amphetamine session, then lock with Control-Command-Q. Do not choose
   Apple menu → Sleep or Log Out.
2. System Settings → Lock Screen → "Require password after screen saver begins or display
   is turned off" → Immediately. The Mac then also locks itself when the display turns off.
3. System Settings → Privacy & Security → Advanced → keep "Log out automatically after
   inactivity" off.

To check, run `pmset -g assertions` during a session: Amphetamine should be listed with
`PreventUserIdleSystemSleep`, and not with `PreventUserIdleDisplaySleep`.

## Android / mobile development (optional)

Google's Android CLI and ten agent skills are installed on the new MacBook but are
not part of the core dotfiles deployment. Skills are downloaded to `~/.claude/skills/`
and `~/.agents/skills/` and are not vendored here.

To install on a fresh machine after the Android CLI is set up:

```bash
bash ~/Projects/dot-files/mobile-skills.sh
```

Skills installed:

| Skill ID | Purpose |
|---|---|
| `android-cli` | Core Android CLI integration |
| `testing-setup` | Android test configuration |
| `android-intent-security` | Intent security analysis |
| `android-permissions-security` | Permission security analysis |
| `jetpack-compose-performance` | Compose performance guidance |
| `android-profiler` | Profiler integration |
| `anr-audit-and-fix` | ANR detection and remediation |
| `edge-to-edge` | Edge-to-edge display support |
| `adaptive` | Adaptive layout guidance |
| `r8-analyzer` | R8/ProGuard analysis |

Installation command (per skill):
```bash
android skills add <skill-id> --agent=claude-code,codex
```

This is never run automatically by `install.sh`. Re-run `mobile-skills.sh` any time
to reinstall or update skills.

## Linux

```bash
sudo apt install stow    # or: sudo dnf install stow
git clone git@github.com:luispsantos/dot-files.git ~/Projects/dot-files
bash ~/Projects/dot-files/install.sh
```

Note: `pbcopy` (`copy-command` in tmux.conf) is macOS-only. On Linux, replace with `xclip -selection clipboard`.

## Repository layout

```
dot-files/
├── .gitignore
├── Brewfile                   core dependencies
├── Brewfile.optional          optional / work-specific
├── install.sh                 bootstrap script
├── mobile-skills.sh           optional: install Android agent skills (run manually)
├── README.md
├── nvim/                      → stowed to ~/.config/nvim/
│   ├── .gitignore
│   ├── .stow-local-ignore
│   ├── nvim-pack-lock.json    pinned plugin versions (deployed as a copy)
│   ├── init.lua
│   └── lua/
├── iterm2/
│   └── Default.json           sanitized profile (imported by hand)
├── tmux/                      → stowed to ~/.config/tmux/
│   ├── .gitignore
│   ├── .stow-local-ignore
│   └── tmux.conf
├── zsh/                       → stowed to ~/
│   ├── .fzf-git.sh
│   ├── .p10k.zsh
│   ├── .stow-local-ignore
│   ├── .zprofile
│   ├── .zprofile.local.example  template (not deployed; copy to ~/.zprofile.local)
│   ├── .zshenv
│   └── .zshrc
└── git/                       → stowed to ~/ (optional)
    ├── .gitconfig.shared
    └── .stow-local-ignore
```
