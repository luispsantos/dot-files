# ~/.zprofile — login shell configuration
# Sourced by login shells (iTerm2, Terminal.app) and explicitly by .zshrc

# Homebrew
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# --- Aliases ---

# Directory listing
alias z="ls -lh"
alias zz="ls -lah"

# Shell
alias x="clear"
alias e="exit"

# Editors
alias n="nvim"
alias v='nvim'
alias aliases="nvim ~/.zprofile"

# Python
alias i="ipython"
alias ii="ipython -i"
alias py="python"      # 'p' is reserved for git push

# Make
alias l="make lint"

# System
alias shut="sudo shutdown -h now"

# Git
alias gs="git status"
alias s="git stash"
alias sp="git stash pop"
alias c="git commit"
alias ca="git commit --amend"
alias p="git push"
alias pf="git push --force"
alias gp="git pull"
alias gl="git log"
alias gc='git_checkout() { git checkout "$@"; }; git_checkout'
alias gb='git_new_branch() { git checkout -b "$@"; }; git_new_branch'
alias gr='git_rebase() { git rebase "$@"; }; git_rebase'

# Docker
alias di="docker images"
alias dp="docker system prune"
alias dr='docker_rmi() { docker rmi "$@"; }; docker_rmi'

# --- Functions ---

# Filter pip freeze output
plist() { pip freeze | grep "$1"; }

# Filter conda list output
clist() { conda list | grep "$1"; }

# Sort requirements.txt alphabetically (case-insensitive)
rsort() {
  python -c "print('\n'.join(sorted(open('requirements.txt').read().splitlines(), key=str.lower)))"
}
