# ~/.zshrc

export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="powerlevel10k/powerlevel10k"

# Add custom completions to fpath BEFORE Oh My Zsh loads (OMZ calls compinit internally)
[[ -d ~/.zfunc ]] && fpath=(~/.zfunc $fpath)

# zsh-syntax-highlighting must be last in the plugin list
plugins=(git zsh-autosuggestions web-search zsh-syntax-highlighting)

source "$ZSH/oh-my-zsh.sh"

# Completion style (OMZ already called compinit; just configure zstyle)
zstyle ':completion:*' menu select

# direnv
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook zsh)"

# fzf key bindings and fuzzy completion
command -v fzf >/dev/null 2>&1 && source <(fzf --zsh)

# fzf-git.sh — enhanced git keybindings for fzf
# Checks the stow-deployed path first, then legacy location on old Mac
if [[ -f ~/.fzf-git.sh ]]; then
  source ~/.fzf-git.sh
fi

# fzf-git.sh wrapper functions
gbb() { _fzf_git_branches "$@"; }
gff() { _fzf_git_files "$@"; }
gt()  { _fzf_git_tags "$@"; }
grr() { _fzf_git_remotes "$@"; }
gfh() { _fzf_git_hashes "$@"; }

# Java — optional; skip if not installed
if command -v /usr/libexec/java_home >/dev/null 2>&1; then
  _java_home="$(/usr/libexec/java_home -v 17 2>/dev/null || /usr/libexec/java_home 2>/dev/null)"
  if [[ -n "$_java_home" ]]; then
    export JAVA_HOME="$_java_home"
    export PATH="$JAVA_HOME/bin:$PATH"
  fi
  unset _java_home
fi

# Rust/Cargo
[[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

# Antigravity / uv local bin
[[ -d "$HOME/.local/bin" ]] && export PATH="$HOME/.local/bin:$PATH"

# Android SDK: an existing ANDROID_HOME or ANDROID_SDK_ROOT takes precedence
typeset -U path PATH  # Keep each PATH entry once, also in nested shells
_android_sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [[ -z "$_android_sdk" && "$OSTYPE" == darwin* ]]; then
  _android_sdk="$HOME/Library/Android/sdk"
fi
if [[ -n "$_android_sdk" && -d "$_android_sdk" ]]; then
  export ANDROID_HOME="$_android_sdk"
  for _dir in platform-tools emulator cmdline-tools/latest/bin; do
    [[ -d "$ANDROID_HOME/$_dir" ]] && path+=("$ANDROID_HOME/$_dir")
  done
  unset _dir
fi
unset _android_sdk

# Neovim: disable fast-exit optimisation (required for Claude Code and Codex)
export NVIM_NOTTYFAST=1

# Powerlevel10k prompt
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh

# Machine-specific overrides: PATH additions, work aliases, service credentials
# Copy zsh/.zprofile.local.example to ~/.zprofile.local and customise
[[ -f ~/.zprofile.local ]] && source ~/.zprofile.local
