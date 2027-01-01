#!/usr/bin/env bash
# tests/zshenv.sh — .zshenv startup tests
#
# Verifies that zsh/.zshenv exits cleanly with and without Rust installed.
#
# Run:  bash tests/zshenv.sh
# Exit: 0 = all pass, 1 = failures

PASS=0; FAIL=0
pass() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL: $1"; }
info() { printf '\n=== %s ===\n' "$1"; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ZSHENV="$REPO/zsh/.zshenv"

info "Z1-Z4: .zshenv startup"

# Z1: Rust present — sources .cargo/env, exits 0
DIR_A=$(mktemp -d -t zshenv_test)
mkdir -p "$DIR_A/.cargo"
echo 'export PATH="$HOME/.cargo/bin:$PATH"' > "$DIR_A/.cargo/env"
HOME="$DIR_A" zsh "$ZSHENV" && pass "Z1: Rust present — exits 0" || fail "Z1: Rust present — non-zero exit"
rm -rf "$DIR_A"

# Z2: Rust absent — skips silently, exits 0
DIR_B=$(mktemp -d -t zshenv_test)
HOME="$DIR_B" zsh "$ZSHENV" && pass "Z2: Rust absent — exits 0" || fail "Z2: Rust absent — non-zero exit"
rm -rf "$DIR_B"

# Z3: setopt err_exit with Rust absent — if-form must not trip err_exit
DIR_C=$(mktemp -d -t zshenv_test)
HOME="$DIR_C" zsh -c "setopt err_exit; source $ZSHENV && echo ok" >/dev/null 2>&1 \
  && pass "Z3: err_exit + Rust absent — exits 0" \
  || fail "Z3: err_exit + Rust absent — non-zero exit (err_exit tripped)"
rm -rf "$DIR_C"

# Z4: No error output when .cargo/env is absent
DIR_D=$(mktemp -d -t zshenv_test)
ERR=$(HOME="$DIR_D" zsh "$ZSHENV" 2>&1)
[[ -z "$ERR" ]] && pass "Z4: no stderr output when Rust absent" || fail "Z4: unexpected output: $ERR"
rm -rf "$DIR_D"

printf '\n'
echo "======================================================"
printf 'zshenv          PASS=%-3d FAIL=%-3d\n' "$PASS" "$FAIL"
echo "======================================================"
[[ $FAIL -eq 0 ]]
