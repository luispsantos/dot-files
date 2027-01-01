#!/usr/bin/env bash
# tests/nvim.sh — Neovim configuration tests
#
# Deploys the nvim package with install.sh into a temporary home and tests the
# result there. Your own Neovim configuration and data are never used.
#
# Requires: nvim 0.13+, git, stow, network access (plugins are cloned).
# Tests for tools that are not installed are reported as SKIP.
#
# Run:  bash tests/nvim.sh
# Exit: 0 = all pass, 1 = failures

PASS=0; FAIL=0; SKIP=0
pass() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL: $1"; }
skip() { SKIP=$((SKIP + 1)); echo "  SKIP: $1"; }
info() { printf '\n=== %s ===\n' "$1"; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCK="$REPO/nvim/nvim-pack-lock.json"
for tool in nvim git stow; do
    command -v "$tool" >/dev/null || { echo "$tool not found in PATH"; exit 1; }
done

T="$(cd "$(mktemp -d -t nvim_test)" && pwd -P)"
SOCKET="nvim-test-$$"
cleanup() { tmux -L "$SOCKET-outer" kill-server 2>/dev/null; tmux -L "$SOCKET" kill-server 2>/dev/null; rm -f "/tmp/tmux-$(id -u)/$SOCKET" "/tmp/tmux-$(id -u)/$SOCKET-outer"; rm -rf "$T"; }
trap cleanup EXIT

# Run a command inside the temporary home, with nothing inherited but PATH
isolated() {
    env -i PATH="$PATH" HOME="$T" USER=test LANG=en_US.UTF-8 TERM=xterm-256color TMPDIR="$T/tmp" \
        XDG_CONFIG_HOME="$T/.config" XDG_DATA_HOME="$T/.local/share" \
        XDG_STATE_HOME="$T/.local/state" XDG_CACHE_HOME="$T/.cache" \
        GIT_TERMINAL_PROMPT=0 "$@"
}
mkdir -p "$T/tmp"
DATA="$T/.local/share/nvim"
PLUGINS="$DATA/site/pack/core/opt"
LIVE="$T/.config/nvim/nvim-pack-lock.json"

# "name revision" per line, from a lockfile or from the installed plugins
locked()    { nvim --clean --headless +'lua for n,p in vim.spairs(vim.json.decode(table.concat(vim.fn.readfile(vim.env.F),"")).plugins) do io.stdout:write(n.." "..p.rev.."\n") end' +qa; }
installed() { local d; for d in "$PLUGINS"/*/; do echo "$(basename "$d") $(git -C "$d" rev-parse HEAD)"; done; }

info "N1: isolation and deployment"
GOT=$(isolated nvim --clean --headless +'lua io.stdout:write(vim.iter({"config","data","state","cache"}):map(vim.fn.stdpath):join(" "))' +qa 2>&1)
for path in $GOT; do [[ "$path" == "$T"/* ]] || { echo "Isolation failed: $path"; exit 1; }; done
pass "N1a: config, data, state and cache are all temporary"
bash "$REPO/install.sh" --stow-dir="$REPO" --home="$T" nvim >"$T/install.log" 2>&1 \
  && pass "N1b: install.sh deploys the package" || fail "N1b: install.sh failed: $(tail -3 "$T/install.log")"

info "N2: first launch installs the pinned revisions"
isolated nvim --headless +'lua local ts = require "plugins.treesitter"; if vim.fn.executable "tree-sitter" == 1 then vim.wait(100000, function() return #ts.missing() == 0 end, 200) end' +qa >"$T/first.log" 2>&1
[[ "$(F="$LOCK" locked 2>/dev/null)" == "$(installed)" ]] \
  && pass "N2a: every plugin is at its pinned revision" || fail "N2a: revisions differ: $(diff <(F="$LOCK" locked) <(installed) | head -5)"
cmp -s "$LOCK" "$LIVE" && pass "N2b: live lockfile still matches the repository" || fail "N2b: first launch changed the live lockfile"
grep -qE 'Error|E[0-9]+:|stack traceback' "$T/first.log" && fail "N2c: errors: $(grep -E 'Error|E[0-9]+:' "$T/first.log" | head -3)" || pass "N2c: no errors"

info "N3: later launches install nothing"
BEFORE=$(installed; ls "$DATA/site/parser" 2>/dev/null)
OUT=$(isolated GIT_ALLOW_PROTOCOL=none nvim --headless +'sleep 1' +qa 2>&1)
[[ -z "$OUT" ]] && pass "N3a: silent without network access" || fail "N3a: output: ${OUT:0:300}"
[[ "$BEFORE" == "$(installed; ls "$DATA/site/parser" 2>/dev/null)" ]] && pass "N3b: plugins and parsers unchanged" || fail "N3b: something was installed"
MINIMAL_PATH="$T/minimal"; mkdir -p "$MINIMAL_PATH"
for tool in nvim git; do ln -s "$(command -v "$tool")" "$MINIMAL_PATH/$tool"; done
OUT=$(PATH="$MINIMAL_PATH:/usr/bin:/bin" isolated nvim --headless "$REPO/nvim/init.lua" +'sleep 1' +qa 2>&1)
[[ -z "$OUT" ]] && pass "N3c: silent without any optional tool" || fail "N3c: output: ${OUT:0:300}"

info "N4: behaviour inside Neovim"
PIDS=()
for suite in keymaps editing languages git navigation external; do
    mkdir -p "$T/work/$suite"
    isolated SUITE=$suite WORK="$T/work/$suite" nvim --headless -c "luafile $REPO/tests/nvim/spec.lua" >"$T/$suite.log" 2>&1 &
    PIDS+=($!)
done
for pid in "${PIDS[@]}"; do wait "$pid"; done
for suite in keymaps editing languages git navigation external; do
    while IFS= read -r line; do
        case "$line" in
            PASS:*) pass "N4 ${line#PASS: }" ;;
            FAIL:*) fail "N4 ${line#FAIL: }" ;;
            SKIP:*) skip "N4 ${line#SKIP: }" ;;
        esac
    done < "$T/$suite.log"
    grep -q "suite completed" "$T/$suite.log" || fail "N4 $suite: did not finish: $(tail -c 300 "$T/$suite.log")"
done

info "N5: inside tmux"
if command -v tmux >/dev/null; then
    # Key bindings and focus events need an attached client, so a second server
    # (the "terminal") displays the one under test. Keys typed there are real input.
    tm()       { tmux -L "$SOCKET" "$@"; }
    terminal() { tmux -L "$SOCKET-outer" "$@"; }
    screen()   { tm capture-pane -p -t 0; }
    active()   { tm display-message -p '#{pane_index}'; }
    until_ok() { local i; for i in $(seq 40); do "$@" && return 0; sleep 0.1; done; return 1; }
    shows()    { screen | grep -q "$1"; }
    at_pane()  { [[ "$(active)" == "$1" ]]; }

    FILE="$T/work/pane.txt"; echo "before" >"$FILE"
    # Only the focus setting from tmux.conf, and the navigator's own tmux half
    grep -E '^set -g focus-events' "$REPO/tmux/tmux.conf" >"$T/tmux.conf"
    isolated tmux -L "$SOCKET" -f "$T/tmux.conf" new-session -d -x 120 -y 30 "nvim $FILE"
    tm run-shell "$PLUGINS/vim-tmux-navigator/vim-tmux-navigator.tmux"
    tm split-window -h "sh"
    isolated tmux -L "$SOCKET-outer" -f /dev/null new-session -d -x 120 -y 30 "tmux -L $SOCKET attach"
    until_ok shows "before"; sleep 1

    [[ "$(tm show -gv focus-events)" == on ]] && pass "N5a: focus-events is on" || fail "N5a: focus-events is off"
    echo "agent edit" >"$FILE"
    until_ok shows "agent edit" && pass "N5b: an edit appears while another pane has focus" || fail "N5b: not reloaded"
    terminal send-keys C-h
    until_ok at_pane 0 && pass "N5c: Ctrl-h enters the Neovim pane" || fail "N5c: active pane $(active)"
    terminal send-keys C-l
    until_ok at_pane 1 && pass "N5d: Ctrl-l leaves Neovim for the next pane" || fail "N5d: active pane $(active)"

    # With the file watcher off, only the focus fallback can notice this edit
    echo "old" >"$T/work/focus.txt"
    tm send-keys -t 0 ":autocmd! nvim.autoread" Enter ":edit $T/work/focus.txt" Enter
    sleep 1; echo "seen on focus" >"$T/work/focus.txt"; sleep 1
    shows "seen on focus" && fail "N5e: the watcher was still active" || pass "N5e: without the watcher the edit is not shown yet"
    terminal send-keys C-h
    until_ok shows "seen on focus" && pass "N5f: returning focus reloads the file" || fail "N5f: FocusGained fallback did not work"
    terminal kill-server 2>/dev/null; tm kill-server 2>/dev/null
else
    skip "N5: tmux not installed"
fi

info "N6: update and rollback leave the repository alone"
P=which-key.nvim
SUM=$(cksum <"$LOCK")
PINNED=$(git -C "$PLUGINS/$P" rev-parse HEAD)
OLDER=$(git -C "$PLUGINS/$P" rev-parse HEAD~3)
sed "s/$PINNED/$OLDER/" "$LOCK" >"$LIVE"
isolated nvim --headless +"packupdate! ++offline ++lockfile $P" +qa >"$T/old.log" 2>&1
[[ "$(git -C "$PLUGINS/$P" rev-parse HEAD)" == "$OLDER" ]] && pass "N6a: ++lockfile moves to an older revision" || fail "N6a: $(tail -c 300 "$T/old.log")"
isolated nvim --headless +"packupdate! $P" +qa >"$T/update.log" 2>&1
NOW=$(git -C "$PLUGINS/$P" rev-parse HEAD)
[[ "$NOW" != "$OLDER" ]] && grep -q "$NOW" "$LIVE" && pass "N6b: an update is recorded in the live lockfile" || fail "N6b: $(tail -c 300 "$T/update.log")"
OUT=$(sed "s/$PINNED/$OLDER/" "$LOCK" >"$LIVE"; bash "$REPO/install.sh" --stow-dir="$REPO" --home="$T" nvim 2>&1)
[[ "$OUT" == *DIFFERS* ]] && pass "N6c: install.sh reports the difference" || fail "N6c: difference not reported"
cp "$LOCK" "$LIVE"
isolated nvim --headless +"packupdate! ++offline ++lockfile" +qa >"$T/rollback.log" 2>&1
[[ "$(F="$LOCK" locked 2>/dev/null)" == "$(installed)" ]] && pass "N6d: restoring the lockfile restores every plugin" || fail "N6d: $(tail -c 300 "$T/rollback.log")"
[[ "$SUM" == "$(cksum <"$LOCK")" ]] && pass "N6e: repository lockfile never changed" || fail "N6e: repository lockfile changed"

printf '\n'
echo "======================================================"
printf 'Neovim          PASS=%-3d FAIL=%-3d SKIP=%d\n' "$PASS" "$FAIL" "$SKIP"
echo "======================================================"
[[ $FAIL -eq 0 ]]
