#!/usr/bin/env bash
# tests/tmux_clipboard.sh — tmux copying tests
#
# Copying must go through pbcopy only. If tmux also sends the text to the terminal
# (OSC 52), iTerm2 blocks it and shows a warning on every copy.
#
# Runs tmux/tmux.conf on its own server, inside a second tmux that plays the terminal
# and records everything it receives. pbcopy is replaced by a stand-in. Your own tmux
# sessions and clipboard are never used.
#
# Run:  bash tests/tmux_clipboard.sh
# Exit: 0 = all pass, 1 = failures

PASS=0; FAIL=0
pass() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL: $1"; }
info() { printf '\n=== %s ===\n' "$1"; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v tmux >/dev/null || { echo "tmux not found in PATH"; exit 1; }

T="$(cd "$(mktemp -d -t tmux_clip.XXXXXX)" && pwd -P)"
tm()       { tmux -S "$T/in" "$@"; }
terminal() { tmux -S "$T/out" "$@"; }
cleanup()  { tm kill-server 2>/dev/null; terminal kill-server 2>/dev/null; rm -rf "$T"; }
trap cleanup EXIT

# Wait up to 5 seconds for a command to succeed
wait_for() { local i; for ((i = 0; i < 100; i++)); do "$@" && return 0; sleep 0.05; done; return 1; }
received() { LC_ALL=C grep -aqF -- "$1" "$T/received"; }

mkdir -p "$T/bin" "$T/.tmux/plugins/tpm"
touch "$T/.zshrc" "$T/received"
printf '#!/bin/sh\ncat >"%s/clip.tmp" && mv "%s/clip.tmp" "%s/clip"\n' "$T" "$T" "$T" >"$T/bin/pbcopy"
printf '#!/bin/sh\n' >"$T/.tmux/plugins/tpm/tpm"   # No plugins
chmod +x "$T/bin/pbcopy" "$T/.tmux/plugins/tpm/tpm"

env -i PATH="$T/bin:$PATH" HOME="$T" USER=test LANG=en_US.UTF-8 TERM=xterm-256color \
    tmux -S "$T/out" -f /dev/null new-session -d -x 100 -y 30 \
    "TERM=xterm-256color tmux -S '$T/in' -f '$REPO/tmux/tmux.conf' new-session \"printf 'alpha bravo charlie\\\\n'; exec sleep 600\""
terminal pipe-pane -O "cat >>'$T/received'"
screen_has() { terminal capture-pane -p | grep -qF "$1"; }
wait_for screen_has "alpha bravo charlie" || { echo "tmux did not start"; terminal capture-pane -p; exit 1; }
[[ "$(tm list-clients -F '#{client_termfeatures}')" == *clipboard* ]] \
  || { echo "the test terminal does not accept OSC 52, so the test would prove nothing"; exit 1; }

# Output reaches the terminal in order: once the marker has arrived, so has everything before it
MARK=0
settle() { MARK=$((MARK + 1)); tm set -g status-left "marker-$MARK."; wait_for received "marker-$MARK."; }
start() { sleep 0.4; rm -f "$T/clip"; : >"$T/received"; }   # The pause keeps clicks apart

# Select "alpha" and wait until it is drawn: tmux skips OSC 52 while it is still redrawing
select_alpha() { terminal send-keys C-Space '[' g 0 v e; wait_for selected; settle; }
selected() { [[ "$(tm display-message -p '#{selection_present}')" == 1 ]]; }

# copies <name> <expected text> — after the keys were sent
copies() {
    wait_for test -f "$T/clip"
    [[ "$(cat "$T/clip" 2>/dev/null)" == "$2" ]] && pass "$1: pbcopy gets the text" || fail "$1: pbcopy got '$(cat "$T/clip" 2>/dev/null)'"
    settle || fail "$1: no output from tmux"
    received $'\e]52;' && fail "$1: text also sent to the terminal (OSC 52)" || pass "$1: nothing sent to the terminal"
}
CLICK=$'\e[<0;8;2M\e[<0;8;2m'   # On "bravo"

info "C1: copying uses pbcopy, without OSC 52"
start; select_alpha; terminal send-keys y;            copies "C1a y" "alpha"
start; select_alpha; terminal send-keys Enter;        copies "C1b Enter" "alpha"
start; terminal send-keys -l "$CLICK$CLICK";          copies "C1c double-click" "bravo"
start; terminal send-keys -l "$CLICK$CLICK$CLICK";    copies "C1d triple-click" "alpha bravo charlie"
start; terminal send-keys -l $'\e[<0;1;2M\e[<32;3;2M\e[<32;5;2M\e[<0;5;2m'; terminal send-keys y
copies "C1e drag, then y" "alpha"

info "C2: programs in a pane"
start; tm new-window "printf '\\033Ptmux;\\033\\033]9;agent-done\\007\\033\\\\'; exec sleep 600"
wait_for received $'\e]9;agent-done' && pass "C2a: notifications still reach the terminal" || fail "C2a: notification lost"
start; tm new-window "printf '\\033]52;c;RVZJTA==\\007'; printf ready; exec sleep 600"
wait_for screen_has ready; settle
received $'\e]52;' || [[ -f "$T/clip" ]] && fail "C2b: a program set the clipboard through tmux" || pass "C2b: programs cannot set the clipboard through tmux"

# Without this, C1 would also pass if the recording missed OSC 52
info "C3: the test can see OSC 52"
tm kill-window; tm kill-window
tm set -s set-clipboard external
start; select_alpha; terminal send-keys y; wait_for test -f "$T/clip"; settle
received $'\e]52;;YWxwaGE=' && pass "C3: recorded when set-clipboard is external" || fail "C3: not recorded"

printf '\n'
echo "======================================================"
printf 'tmux clipboard  PASS=%-3d FAIL=%-3d\n' "$PASS" "$FAIL"
echo "======================================================"
[[ $FAIL -eq 0 ]]
