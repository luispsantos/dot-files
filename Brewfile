# Brewfile — core dependencies
# Install: brew bundle install --file=Brewfile
# Check:   brew bundle check --file=Brewfile
#
# Not listed here: basedpyright, the Python language server. Installing it with
# uv avoids a system-wide Node:  uv tool install basedpyright==1.39.10

# Taps
tap "homebrew/bundle"

# CLI tools
brew "git"
brew "gh"           # GitHub CLI
brew "stow"         # Symlink farm manager (used by install.sh)
brew "tmux"
brew "neovim"
brew "fzf"          # Fuzzy finder (required by .zshrc and fzf-git.sh)
brew "ripgrep"      # rg — required by Neovim Telescope live_grep
brew "fd"           # fd — required by Neovim Telescope file_find
brew "tree-sitter-cli"  # Builds Neovim Treesitter parsers
brew "ruff"         # Python linter and formatter (Neovim, command line)
brew "jq"           # JSON processor
brew "wget"
brew "tree"
brew "uv"           # Python package manager
brew "direnv"       # Per-directory environment variables

# Version managers
brew "openjdk@17"   # Java 17 (optional; guarded in .zshrc)

# macOS apps
cask "iterm2"
cask "font-meslo-lg-nerd-font"  # Icons in the tmux bar; see iTerm2 in README.md
cask "visual-studio-code"
