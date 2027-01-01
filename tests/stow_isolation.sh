#!/usr/bin/env bash
# tests/stow_isolation.sh — Stow behaviour regression tests
#
# Tests Stow semantics directly (no install.sh involvement).
# Requires: GNU Stow 2.4+ in PATH
#
# Run:  bash tests/stow_isolation.sh
# Exit: 0 = all pass, 1 = failures

PASS=0; FAIL=0; SKIP=0
pass() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL: $1"; }
skip() { SKIP=$((SKIP + 1)); echo "  SKIP: $1 [REASON: $2]"; }
info() { printf '\n=== %s ===\n' "$1"; }

STOW="$(command -v stow)" || { echo "stow not found in PATH"; exit 1; }
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

cleanup_dirs() { rm -rf "$@"; }

# ── T1: .stow-local-ignore replaces Stow defaults ────────────────────────────
info "T1: .stow-local-ignore semantics (replaces, does not append)"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg/subdir"
touch "$S/pkg/file.txt" "$S/pkg/.gitignore" "$S/pkg/subdir/deep.txt"
echo '^\.gitignore$' > "$S/pkg/.stow-local-ignore"
"$STOW" --no-folding --dir="$S" --target="$T" pkg 2>/dev/null
[[ -L "$T/file.txt" ]]     && pass "T1a: file.txt linked"            || fail "T1a: file.txt not linked"
[[ ! -e "$T/.gitignore" ]] && pass "T1b: .gitignore excluded"        || fail "T1b: .gitignore was linked"
[[ -L "$T/subdir/deep.txt" ]] && pass "T1c: nested file linked"      || fail "T1c: nested file not linked"
[[ -L "$T/subdir" ]]       && fail "T1d: subdir is a symlink (folding occurred)" || pass "T1d: subdir is a real dir (--no-folding)"
"$STOW" --no-folding --dir="$S" --target="$T" -D pkg 2>/dev/null
cleanup_dirs "$S" "$T"

# ── T2: nvim package ignore list (actual .stow-local-ignore from repo) ────────
info "T2: nvim .stow-local-ignore excludes correct files"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/nvim/lua"
cp "$REPO/nvim/.stow-local-ignore" "$S/nvim/.stow-local-ignore"
touch "$S/nvim/init.lua" "$S/nvim/.git" "$S/nvim/nvim-pack-lock.json" "$S/nvim/README.md"
mkdir -p "$S/nvim/.venv" "$S/nvim/spell"
touch "$S/nvim/.venv/pyvenv.cfg" "$S/nvim/spell/en.utf-8.add"
"$STOW" --no-folding --dir="$S" --target="$T" nvim 2>/dev/null
[[ -L "$T/init.lua" ]]         && pass "T2a: init.lua linked"            || fail "T2a: init.lua not linked"
[[ ! -e "$T/nvim-pack-lock.json" ]] && pass "T2b: nvim-pack-lock.json excluded" || fail "T2b: nvim-pack-lock.json linked"
[[ ! -e "$T/.git" ]]           && pass "T2c: .git excluded"              || fail "T2c: .git linked"
[[ ! -e "$T/.venv" ]]          && pass "T2d: .venv excluded"             || fail "T2d: .venv linked"
[[ ! -e "$T/spell" ]]          && pass "T2e: spell/ excluded"            || fail "T2e: spell/ linked"
[[ ! -e "$T/README.md" ]]      && pass "T2f: README.md excluded"         || fail "T2f: README.md linked"
"$STOW" --no-folding --dir="$S" --target="$T" -D nvim 2>/dev/null
cleanup_dirs "$S" "$T"

# ── T3: zsh package ignore list ───────────────────────────────────────────────
info "T3: zsh .stow-local-ignore excludes runtime files"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/zsh"
cp "$REPO/zsh/.stow-local-ignore" "$S/zsh/.stow-local-ignore"
touch "$S/zsh/.zshrc" "$S/zsh/.zprofile" "$S/zsh/.zshenv"
touch "$S/zsh/.zsh_history" "$S/zsh/.zcompdump-host-5.9" "$S/zsh/.zprofile.local"
"$STOW" --no-folding --dir="$S" --target="$T" zsh 2>/dev/null
[[ -L "$T/.zshrc" ]]          && pass "T3a: .zshrc linked"              || fail "T3a: .zshrc not linked"
[[ -L "$T/.zprofile" ]]       && pass "T3b: .zprofile linked"           || fail "T3b: .zprofile not linked"
[[ ! -e "$T/.zsh_history" ]]  && pass "T3c: .zsh_history excluded"      || fail "T3c: .zsh_history linked"
[[ ! -e "$T/.zcompdump-host-5.9" ]] && pass "T3d: .zcompdump excluded"  || fail "T3d: .zcompdump linked"
[[ ! -e "$T/.zprofile.local" ]] && pass "T3e: .zprofile.local excluded" || fail "T3e: .zprofile.local linked"
"$STOW" --no-folding --dir="$S" --target="$T" -D zsh 2>/dev/null
cleanup_dirs "$S" "$T"

# ── T4: tmux package ignore list ──────────────────────────────────────────────
info "T4: tmux .stow-local-ignore excludes plugins/"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/tmux/plugins/catppuccin"
cp "$REPO/tmux/.stow-local-ignore" "$S/tmux/.stow-local-ignore"
touch "$S/tmux/tmux.conf" "$S/tmux/plugins/catppuccin/catppuccin.tmux"
"$STOW" --no-folding --dir="$S" --target="$T" tmux 2>/dev/null
[[ -L "$T/tmux.conf" ]] && pass "T4a: tmux.conf linked"  || fail "T4a: tmux.conf not linked"
[[ ! -e "$T/plugins" ]] && pass "T4b: plugins/ excluded"  || fail "T4b: plugins/ linked"
"$STOW" --no-folding --dir="$S" --target="$T" -D tmux 2>/dev/null
cleanup_dirs "$S" "$T"

# ── T5: nested directories (3 levels) — no folding ───────────────────────────
info "T5: --no-folding at 3 nesting levels"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg/a/b/c"
touch "$S/pkg/a/b/c/leaf.txt"
"$STOW" --no-folding --dir="$S" --target="$T" pkg 2>/dev/null
[[ -d "$T/a" && ! -L "$T/a" ]]     && pass "T5a: a/ is real dir"         || fail "T5a: a/ is a symlink"
[[ -d "$T/a/b" && ! -L "$T/a/b" ]] && pass "T5b: a/b/ is real dir"       || fail "T5b: a/b/ is a symlink"
[[ -d "$T/a/b/c" && ! -L "$T/a/b/c" ]] && pass "T5c: a/b/c/ is real dir" || fail "T5c: a/b/c/ is a symlink"
[[ -L "$T/a/b/c/leaf.txt" ]]        && pass "T5d: leaf.txt is symlink"    || fail "T5d: leaf.txt not linked"
"$STOW" --no-folding --dir="$S" --target="$T" -D pkg 2>/dev/null
cleanup_dirs "$S" "$T"

# ── T6: foreign symlink — stow refuses to overwrite ───────────────────────────
info "T6: foreign symlink blocks stow"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg"
touch "$S/pkg/file.txt"
ln -s /dev/null "$T/file.txt"
STOW_OUT=$("$STOW" --no-folding --dir="$S" --target="$T" pkg 2>&1) && RC=0 || RC=$?
[[ $RC -ne 0 ]] && pass "T6a: stow exits non-zero on foreign symlink conflict" || fail "T6a: stow exited 0 (should fail)"
[[ "$(readlink "$T/file.txt")" == "/dev/null" ]] && pass "T6b: foreign symlink preserved" || fail "T6b: foreign symlink modified"
cleanup_dirs "$S" "$T"

# ── T7: broken symlink — stow refuses to overwrite ────────────────────────────
info "T7: broken symlink blocks stow"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg"
touch "$S/pkg/file.txt"
ln -s /nonexistent_xyz_qwerty "$T/file.txt"
STOW_OUT=$("$STOW" --no-folding --dir="$S" --target="$T" pkg 2>&1) && RC=0 || RC=$?
[[ $RC -ne 0 ]] && pass "T7a: stow exits non-zero on broken symlink conflict" || fail "T7a: stow exited 0 (should fail)"
[[ "$(readlink "$T/file.txt")" == "/nonexistent_xyz_qwerty" ]] && pass "T7b: broken symlink preserved" || fail "T7b: broken symlink modified"
cleanup_dirs "$S" "$T"

# ── T8: dry-run (--no) — zero filesystem writes ───────────────────────────────
info "T8: stow --no (dry-run) produces no filesystem changes"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg/subdir"
touch "$S/pkg/file.txt" "$S/pkg/subdir/deep.txt"
"$STOW" --no --no-folding --dir="$S" --target="$T" -v pkg 2>/dev/null
[[ ! -e "$T/file.txt" ]]  && pass "T8a: file.txt not created in dry-run"  || fail "T8a: file.txt was created"
[[ ! -e "$T/subdir" ]]    && pass "T8b: subdir not created in dry-run"    || fail "T8b: subdir was created"
cleanup_dirs "$S" "$T"

# ── T9: idempotency — restow preserves correct symlinks ──────────────────────
info "T9: idempotency (second install identical to first)"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg"
touch "$S/pkg/file.txt"
"$STOW" --no-folding --dir="$S" --target="$T" pkg 2>/dev/null
INODE1=$(stat -f "%i" "$T/file.txt")
"$STOW" --no-folding --dir="$S" --target="$T" -R pkg 2>/dev/null
INODE2=$(stat -f "%i" "$T/file.txt")
[[ "$INODE1" == "$INODE2" ]] && pass "T9: restow preserves inode of correct symlink" || fail "T9: inode changed on restow"
cleanup_dirs "$S" "$T"

# ── T10: unstow preserves unmanaged files ─────────────────────────────────────
info "T10: unstow leaves unmanaged files intact"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg"
touch "$S/pkg/managed.txt"
"$STOW" --no-folding --dir="$S" --target="$T" pkg 2>/dev/null
# Add an unmanaged file to the target after stowing
echo "unmanaged" > "$T/unmanaged.txt"
"$STOW" --no-folding --dir="$S" --target="$T" -D pkg 2>/dev/null
[[ ! -e "$T/managed.txt" ]] && pass "T10a: managed symlink removed after unstow" || fail "T10a: managed symlink still exists"
[[ -f "$T/unmanaged.txt" ]] && pass "T10b: unmanaged file preserved after unstow" || fail "T10b: unmanaged file deleted"
cleanup_dirs "$S" "$T"

# ── T11: runtime-generated files survive unstow ───────────────────────────────
info "T11: runtime-generated files (not in package) survive unstow"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/pkg"
touch "$S/pkg/init.lua"
"$STOW" --no-folding --dir="$S" --target="$T" pkg 2>/dev/null
# Simulate a runtime-generated file (like nvim-pack-lock.json) placed after stowing
echo '{}' > "$T/nvim-pack-lock.json"
"$STOW" --no-folding --dir="$S" --target="$T" -D pkg 2>/dev/null
[[ -f "$T/nvim-pack-lock.json" ]] && pass "T11: runtime file untouched by unstow" || fail "T11: runtime file deleted by unstow"
cleanup_dirs "$S" "$T"

# ── T12: fzf-git.sh filename mapping (leading dot preserved) ─────────────────
info "T12: fzf-git.sh stow maps to ~/.fzf-git.sh"
S=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$S/zsh"
touch "$S/zsh/.fzf-git.sh"
"$STOW" --no-folding --dir="$S" --target="$T" zsh 2>/dev/null
[[ -L "$T/.fzf-git.sh" ]] && pass "T12: .fzf-git.sh maps correctly (leading dot)" || fail "T12: .fzf-git.sh not at expected path"
"$STOW" --no-folding --dir="$S" --target="$T" -D zsh 2>/dev/null
cleanup_dirs "$S" "$T"

# ── T13: component isolation — unstow one, other untouched ───────────────────
info "T13: component isolation"
S=$(mktemp -d); T_NVIM=$(mktemp -d); T_ZSH=$(mktemp -d)
mkdir -p "$S/nvim" "$S/zsh"
touch "$S/nvim/init.lua" "$S/zsh/.zshrc"
"$STOW" --no-folding --dir="$S" --target="$T_NVIM" nvim 2>/dev/null
"$STOW" --no-folding --dir="$S" --target="$T_ZSH"  zsh  2>/dev/null
# Unstow nvim only
"$STOW" --no-folding --dir="$S" --target="$T_NVIM" -D nvim 2>/dev/null
[[ ! -e "$T_NVIM/init.lua" ]] && pass "T13a: nvim symlink removed after unstow nvim" || fail "T13a: nvim symlink still exists"
[[ -L "$T_ZSH/.zshrc" ]]     && pass "T13b: zsh symlink intact after unstow nvim"   || fail "T13b: zsh symlink affected"
"$STOW" --no-folding --dir="$S" --target="$T_ZSH" -D zsh 2>/dev/null
cleanup_dirs "$S" "$T_NVIM" "$T_ZSH"

printf '\n'
echo "======================================================"
printf 'Stow isolation  PASS=%-3d FAIL=%-3d SKIP=%d\n' "$PASS" "$FAIL" "$SKIP"
echo "======================================================"
[[ $FAIL -eq 0 ]]
