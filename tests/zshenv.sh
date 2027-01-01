#!/usr/bin/env bash
# tests/zshenv.sh — zsh startup tests
#
# Verifies that zsh/.zshenv exits cleanly with and without Rust installed, and
# that zsh/.zshrc adds the Android SDK to PATH only when appropriate.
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

info "Z5-Z9: Android SDK in .zshrc"

# A temporary home with the real .zshrc and an empty Oh My Zsh
DIR_E=$(mktemp -d -t zshenv_test)
SDK="$DIR_E/Library/Android/sdk"; OTHER="$DIR_E/other-sdk"
mkdir -p "$DIR_E/.oh-my-zsh" "$OTHER/platform-tools"
: > "$DIR_E/.oh-my-zsh/oh-my-zsh.sh"
ln -s "$REPO/zsh/.zshrc" "$DIR_E/.zshrc"
ln -s "$REPO/zsh/.zprofile" "$DIR_E/.zprofile"
# android_path FLAGS [VAR=value...]: print ANDROID_HOME and its PATH entries
android_path() {
    local flags="$1"; shift
    env -i HOME="$DIR_E" TERM=dumb PATH=/usr/bin:/bin "$@" zsh "$flags" \
        'print -r -- "${ANDROID_HOME-unset}" ${(M)path:#*(/platform-tools|/emulator|/cmdline-tools/latest/bin)}' 2>/dev/null
}

[[ "$(android_path -ic)" == "unset" ]] && pass "Z5: no SDK — nothing added" || fail "Z5: $(android_path -ic)"
if [[ "$(uname)" == Darwin ]]; then
    mkdir -p "$SDK/platform-tools" "$SDK/emulator" "$SDK/cmdline-tools/latest/bin"
    WANT="$SDK $SDK/platform-tools $SDK/emulator $SDK/cmdline-tools/latest/bin"
    [[ "$(android_path -ic)" == "$WANT" ]] && pass "Z6a: default SDK in an interactive shell" || fail "Z6a: $(android_path -ic)"
    [[ "$(android_path -lic)" == "$WANT" ]] && pass "Z6b: default SDK in a login shell" || fail "Z6b: $(android_path -lic)"
    GOT=$(android_path -ic PATH="$SDK/platform-tools:$SDK/emulator:/usr/bin:/bin")
    [[ "$(tr ' ' '\n' <<<"$GOT" | sort)" == "$(tr ' ' '\n' <<<"$WANT" | sort)" ]] && pass "Z7: existing entries are not repeated" || fail "Z7: $GOT"
fi
[[ "$(android_path -ic ANDROID_HOME="$OTHER")" == "$OTHER $OTHER/platform-tools" ]] && pass "Z8a: ANDROID_HOME wins; absent folders are skipped" || fail "Z8a: $(android_path -ic ANDROID_HOME="$OTHER")"
[[ "$(android_path -ic ANDROID_SDK_ROOT="$OTHER")" == "$OTHER $OTHER/platform-tools" ]] && pass "Z8b: ANDROID_SDK_ROOT is respected" || fail "Z8b: $(android_path -ic ANDROID_SDK_ROOT="$OTHER")"
[[ "$(android_path -ic ANDROID_HOME=/nonexistent)" == "/nonexistent" ]] && pass "Z9: an override that does not exist is left alone" || fail "Z9: $(android_path -ic ANDROID_HOME=/nonexistent)"
rm -rf "$DIR_E"

printf '\n'
echo "======================================================"
printf 'zshenv          PASS=%-3d FAIL=%-3d\n' "$PASS" "$FAIL"
echo "======================================================"
[[ $FAIL -eq 0 ]]
