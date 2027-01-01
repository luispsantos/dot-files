#!/usr/bin/env bash
# tests/bootstrap.sh — install.sh regression tests
#
# Tests install.sh behaviour against isolated temporary homes.
# Requires: GNU Stow 2.4+ and bash 4+ in PATH.
#
# Run:  bash tests/bootstrap.sh
# Exit: 0 = all pass, 1 = failures

PASS=0; FAIL=0; SKIP=0
pass() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL: $1"; }
skip() { SKIP=$((SKIP + 1)); echo "  SKIP: $1 [REASON: $2]"; }
info() { printf '\n=== %s ===\n' "$1"; }

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL="$REPO/install.sh"
run() { OUTPUT=$(bash "$@" 2>&1); RCODE=$?; true; }

cleanup() { rm -rf "$@"; }

# ── B1: dry-run writes nothing (complete filesystem invariance) ───────────────
info "B1: --dry-run writes nothing"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" --dry-run --stow-dir="$REPO" --home="$H"
FILE_COUNT=$(find "$H" -not -type d 2>/dev/null | wc -l | tr -d ' ')
[[ "$FILE_COUNT" -eq 0 ]] && pass "B1a: no files created in dry-run home" || fail "B1a: $FILE_COUNT file(s) created in dry-run"
BACKUP_COUNT=0
[[ -d "$H/.local" ]] && BACKUP_COUNT=$(find "$H/.local" -maxdepth 4 -name "dotfiles-backup-*" -type d 2>/dev/null | wc -l | tr -d ' ')
[[ "$BACKUP_COUNT" -eq 0 ]] && pass "B1b: no backup dir created in dry-run" || fail "B1b: backup dir created in dry-run"
cleanup "$H"

# ── B2: dry-run reports planned operations for absent target ──────────────────
info "B2: dry-run reports planned ops when target dir is absent"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" --dry-run --stow-dir="$REPO" --home="$H" nvim
[[ "$OUTPUT" =~ "LINK" || "$OUTPUT" =~ "does not yet exist" ]] \
  && pass "B2: dry-run reports planned links for absent target" \
  || fail "B2: unexpected dry-run output (got: ${OUTPUT:0:200})"
cleanup "$H"

# ── B3: dry-run with real-file conflicts shows warnings and continues ─────────
info "B3: dry-run with conflicts shows warnings, does not exit"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
echo "# existing" > "$H/.config/nvim/init.lua"
run "$INSTALL" --dry-run --stow-dir="$REPO" --home="$H" nvim
[[ "$OUTPUT" =~ "would be backed up" || "$OUTPUT" =~ "would require --force" ]] \
  && pass "B3a: dry-run reports conflict without exiting" \
  || fail "B3a: dry-run did not report conflict (got: ${OUTPUT:0:200})"
# No symlink should be created
[[ ! -L "$H/.config/nvim/init.lua" ]] && pass "B3b: dry-run did not create symlink" || fail "B3b: dry-run created symlink"
cleanup "$H"
# Real zsh files in the way: the preview used to stop after the preflight with exit code 1
H=$(mktemp -d -t dotfiles_test)
echo "# mine" > "$H/.zshrc"; echo "# mine too" > "$H/.zprofile"
snapshot() { find "$H" -exec stat -f '%N %p %m %z' {} + 2>/dev/null || find "$H" -printf '%p %m %T@ %s\n'; }
BEFORE=$(snapshot | sort; cat "$H/.zshrc" "$H/.zprofile")
run "$INSTALL" --dry-run --stow-dir="$REPO" --home="$H" zsh
[[ $RCODE -eq 0 && "$OUTPUT" =~ "Dry run complete" && "$OUTPUT" =~ ".p10k.zsh" ]] \
  && pass "B3c: dry-run shows the whole plan despite conflicts" || fail "B3c: stopped early, exit $RCODE (got: ${OUTPUT: -200})"
[[ "$BEFORE" == "$(snapshot | sort; cat "$H/.zshrc" "$H/.zprofile")" ]] && pass "B3d: dry-run left the home untouched" || fail "B3d: dry-run changed the home"
run "$INSTALL" --stow-dir="$REPO" --home="$H" zsh
[[ $RCODE -ne 0 && ! -L "$H/.zshenv" && "$(cat "$H/.zshrc")" == "# mine" ]] && pass "B3e: a real run without --force still refuses" || fail "B3e: conflicting files were not protected"
cleanup "$H"

# ── B4: argument parsing ──────────────────────────────────────────────────────
info "B4: argument parsing"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" "--stow-dir=$REPO" "--home=$H" --dry-run
[[ "$OUTPUT" =~ "nvim" || "$OUTPUT" =~ "Stow dir" ]] \
  && pass "B4a: --stow-dir= equals form accepted" \
  || fail "B4a: --stow-dir= form rejected (got: ${OUTPUT:0:200})"
run "$INSTALL" --dry-run --stow-dir="$REPO" --home="$H" zsh
[[ "$OUTPUT" =~ "zsh" ]] && pass "B4b: positional component arg accepted" || fail "B4b: positional component not recognized"
cleanup "$H"

# ── B5: foreign symlink always blocks, even with --force ─────────────────────
info "B5: foreign symlink blocks deploy (even with --force)"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
ln -s /dev/null "$H/.config/nvim/init.lua"
run "$INSTALL" --force --stow-dir="$REPO" --home="$H" nvim
[[ "$OUTPUT" =~ "foreign" || "$OUTPUT" =~ "BLOCK" || "$OUTPUT" =~ "symlink" || "$OUTPUT" =~ "conflict" ]] \
  && pass "B5a: foreign symlink conflict reported" \
  || fail "B5a: foreign symlink not flagged (got: ${OUTPUT:0:200})"
[[ "$(readlink "$H/.config/nvim/init.lua")" == "/dev/null" ]] \
  && pass "B5b: original foreign symlink preserved" \
  || fail "B5b: original symlink was modified"
cleanup "$H"

# ── B6: real-file conflict with --force — backup created, stow applied ────────
info "B6: real-file conflict + --force: backup and deploy"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
echo "# existing config" > "$H/.config/nvim/init.lua"
run "$INSTALL" --force --stow-dir="$REPO" --home="$H" nvim
[[ -L "$H/.config/nvim/init.lua" ]] && pass "B6a: init.lua is now a symlink" || fail "B6a: init.lua not a symlink (got: ${OUTPUT:0:200})"
BACKUP_DIR=$(find "$H/.local/state" -maxdepth 2 -name "dotfiles-backup-*" -type d 2>/dev/null | head -1)
if [[ -n "$BACKUP_DIR" ]]; then
    pass "B6b: backup directory created"
    [[ -f "$BACKUP_DIR/MANIFEST" ]] && pass "B6c: MANIFEST file exists" || fail "B6c: MANIFEST missing"
    [[ $(stat -f "%OLp" "$BACKUP_DIR") == "700" ]] && pass "B6d: backup dir chmod 700" || fail "B6d: wrong permissions"
    [[ -f "$BACKUP_DIR/restore.sh" ]] && pass "B6e: restore.sh generated" || fail "B6e: restore.sh missing"
    [[ $(stat -f "%OLp" "$BACKUP_DIR/restore.sh") == "700" ]] && pass "B6f: restore.sh chmod 700" || fail "B6f: restore.sh wrong perms"
else
    fail "B6b: no backup directory found"
    skip "B6c-f" "no backup dir"
fi
cleanup "$H"

# ── B7: restore.sh reports conflicts, does not silently overwrite ─────────────
info "B7: restore.sh checks for conflicts before overwriting"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
echo "# existing config" > "$H/.config/nvim/init.lua"
run "$INSTALL" --force --stow-dir="$REPO" --home="$H" nvim
BACKUP_DIR=$(find "$H/.local/state" -maxdepth 2 -name "dotfiles-backup-*" -type d 2>/dev/null | head -1)
if [[ -n "$BACKUP_DIR" && -f "$BACKUP_DIR/restore.sh" ]]; then
    # Unstow so the symlink is gone, then put a different file in its place
    stow --dir="$REPO" --target="$H/.config/nvim" --no-folding -D nvim 2>/dev/null
    echo "# post-install file" > "$H/.config/nvim/init.lua"
    # restore.sh should report CONFLICT and not overwrite
    RESTORE_OUT=$(bash "$BACKUP_DIR/restore.sh" 2>&1) || true
    [[ "$RESTORE_OUT" =~ "CONFLICT" ]] && pass "B7a: restore.sh reports conflict for existing file" || fail "B7a: restore.sh did not report conflict (got: $RESTORE_OUT)"
    [[ "$(cat "$H/.config/nvim/init.lua")" == "# post-install file" ]] \
      && pass "B7b: existing file not overwritten by restore.sh" \
      || fail "B7b: existing file was silently overwritten"
else
    skip "B7: restore.sh conflict check" "no backup dir or restore.sh"
fi
cleanup "$H"

# ── B8: restore.sh restores file when path is absent ─────────────────────────
info "B8: restore.sh restores absent paths successfully"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
echo "# original" > "$H/.config/nvim/init.lua"
run "$INSTALL" --force --stow-dir="$REPO" --home="$H" nvim
BACKUP_DIR=$(find "$H/.local/state" -maxdepth 2 -name "dotfiles-backup-*" -type d 2>/dev/null | head -1)
if [[ -n "$BACKUP_DIR" && -f "$BACKUP_DIR/restore.sh" ]]; then
    # Unstow; path is now gone (stow removed the symlink, original was backed up)
    stow --dir="$REPO" --target="$H/.config/nvim" --no-folding -D nvim 2>/dev/null
    # init.lua should now be absent (it was replaced by a symlink, then unstowed)
    if [[ ! -e "$H/.config/nvim/init.lua" ]]; then
        RESTORE_OUT=$(bash "$BACKUP_DIR/restore.sh" 2>&1) || true
        [[ -f "$H/.config/nvim/init.lua" ]] && pass "B8a: restore.sh restored absent file" || fail "B8a: restore.sh did not restore file (got: $RESTORE_OUT)"
        [[ "$(cat "$H/.config/nvim/init.lua")" == "# original" ]] && pass "B8b: restored content matches backup" || fail "B8b: restored content wrong"
    else
        skip "B8: restore to absent path" "init.lua still exists after unstow"
    fi
else
    skip "B8: restore to absent path" "no backup dir or restore.sh"
fi
cleanup "$H"

# ── B9: nvim-pack-lock.json diff reporting ────────────────────────────────────────
info "B9: deploy_nvim_lock reports mismatch when target exists and differs"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
echo '{"different": "lockfile"}' > "$H/.config/nvim/nvim-pack-lock.json"
run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
[[ "$OUTPUT" =~ "DIFFERS" || "$OUTPUT" =~ "differs" ]] \
  && pass "B9a: mismatch reported when nvim-pack-lock.json differs" \
  || fail "B9a: mismatch not reported (got: ${OUTPUT:0:200})"
[[ "$(cat "$H/.config/nvim/nvim-pack-lock.json")" == '{"different": "lockfile"}' ]] \
  && pass "B9b: differing nvim-pack-lock.json not silently overwritten" \
  || fail "B9b: nvim-pack-lock.json was overwritten"
cleanup "$H"

# ── B10: nvim-pack-lock.json matches — no warning ──────────────────────────────────
info "B10: deploy_nvim_lock is silent when target matches baseline"
H=$(mktemp -d -t dotfiles_test)
mkdir -p "$H/.config/nvim"
cp "$REPO/nvim/nvim-pack-lock.json" "$H/.config/nvim/nvim-pack-lock.json"
run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
[[ ! "$OUTPUT" =~ "DIFFERS" && ! "$OUTPUT" =~ "differs" ]] \
  && pass "B10: no diff warning when nvim-pack-lock.json matches baseline" \
  || fail "B10: spurious diff warning when files are identical"
cleanup "$H"

# ── B10c: lockfile is a copy, so live changes never reach the repository ─────
info "B10c: nvim-pack-lock.json is deployed as a regular file"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
LIVE="$H/.config/nvim/nvim-pack-lock.json"
[[ -f "$LIVE" && ! -L "$LIVE" ]] && pass "B10c: regular file, not a symlink" || fail "B10c: lockfile missing or a symlink"
cmp -s "$REPO/nvim/nvim-pack-lock.json" "$LIVE" && pass "B10d: identical to the baseline" || fail "B10d: content differs"
BEFORE=$(cksum < "$REPO/nvim/nvim-pack-lock.json")
echo '{"changed": true}' > "$LIVE"
[[ "$(cksum < "$REPO/nvim/nvim-pack-lock.json")" == "$BEFORE" ]] && pass "B10e: live change leaves the repository alone" || fail "B10e: repository lockfile changed"
rm "$LIVE"; ln -s "$REPO/nvim/nvim-pack-lock.json" "$LIVE"
run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
[[ "$OUTPUT" =~ "is a symlink" && -L "$LIVE" ]] && pass "B10f: symlinked lockfile reported, not replaced" || fail "B10f: symlinked lockfile not reported"
cleanup "$H"

# ── B11: no credentials in dry-run output ─────────────────────────────────────
info "B11: dry-run output contains no credential values"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" --dry-run --stow-dir="$REPO" --home="$H"
CRED_MATCH=$(echo "$OUTPUT" | grep -Ei 'api[_-]?key[[:space:]]*=[^(]|sk-ant|sk-proj|tvly-[a-zA-Z0-9]' || true)
[[ -z "$CRED_MATCH" ]] && pass "B11: no credential values in dry-run output" || fail "B11: credential found: $CRED_MATCH"
cleanup "$H"

# ── B12: invalid stow dir exits non-zero ──────────────────────────────────────
info "B12: invalid stow dir exits non-zero"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" --stow-dir="/nonexistent_xyz_path" --home="$H"
[[ $RCODE -ne 0 ]] && pass "B12: exits non-zero for invalid stow dir" || fail "B12: should exit non-zero"
cleanup "$H"

# ── B13: idempotent install (second run finds only correct_stow) ──────────────
info "B13: second install is idempotent (all correct_stow, no errors)"
H=$(mktemp -d -t dotfiles_test)
# First install
run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
if [[ $RCODE -eq 0 ]]; then
    # Second install — should succeed without backing up anything
    run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
    [[ $RCODE -eq 0 ]] && pass "B13a: second install exits 0" || fail "B13a: second install failed (exit $RCODE)"
    BACKUP_COUNT=$(find "$H/.local" -maxdepth 4 -name "dotfiles-backup-*" -type d 2>/dev/null | wc -l | tr -d ' ')
    [[ "$BACKUP_COUNT" -eq 0 ]] && pass "B13b: no backup created on second install (all correct_stow)" || fail "B13b: backup created on second install"
else
    skip "B13: idempotency" "first install failed"
fi
cleanup "$H"

# ── B14: upgrading from an older package removes only its own stale links ─────
info "B14: stale links are pruned, everything else is kept"
H=$(mktemp -d -t dotfiles_test); R=$(mktemp -d -t dotfiles_test)
cp -R "$REPO/nvim" "$R/nvim"
mkdir -p "$R/nvim/lua/custom/plugins"
echo "return {}" > "$R/nvim/lua/custom/plugins/old.lua"
echo "return {}" > "$R/nvim/lua/custom/mixed.lua"
run "$INSTALL" --stow-dir="$R" --home="$H" nvim
N="$H/.config/nvim"
[[ -L "$N/lua/custom/plugins/old.lua" ]] && pass "B14a: old file linked" || fail "B14a: setup failed (got: ${OUTPUT:0:200})"
rm -r "$R/nvim/lua/custom"                          # the new revision drops these files
echo "mine" > "$N/lua/custom/mine.lua"              # unmanaged file
ln -s /nonexistent_xyz "$N/lua/custom/foreign.lua"  # unmanaged dangling link
echo "{}" > "$N/lazy-lock.json"                     # left over from lazy.nvim
run "$INSTALL" --dry-run --stow-dir="$R" --home="$H" nvim
[[ "$OUTPUT" =~ "Would remove stale link" && -L "$N/lua/custom/plugins/old.lua" ]] \
  && pass "B14b: dry-run reports stale links and keeps them" || fail "B14b: dry-run wrong (got: ${OUTPUT:0:300})"
run "$INSTALL" --stow-dir="$R" --home="$H" nvim
[[ $RCODE -eq 0 ]] && pass "B14c: upgrade exits 0" || fail "B14c: exit $RCODE"
[[ ! -L "$N/lua/custom/plugins/old.lua" && ! -L "$N/lua/custom/mixed.lua" ]] && pass "B14d: stale links removed" || fail "B14d: stale link remains"
[[ ! -d "$N/lua/custom/plugins" ]] && pass "B14e: emptied directory removed" || fail "B14e: empty directory remains"
[[ "$(cat "$N/lua/custom/mine.lua")" == "mine" ]] && pass "B14f: unmanaged file kept" || fail "B14f: unmanaged file lost"
[[ -L "$N/lua/custom/foreign.lua" ]] && pass "B14g: foreign dangling link kept" || fail "B14g: foreign link removed"
[[ -L "$N/init.lua" && -e "$N/init.lua" ]] && pass "B14h: current links intact" || fail "B14h: current link damaged"
[[ -f "$N/lazy-lock.json" && "$OUTPUT" =~ "no longer used" ]] && pass "B14i: old lazy-lock.json reported and kept" || fail "B14i: lazy-lock.json handling wrong"
cleanup "$H" "$R"

# ── B15: documentation and metadata are not deployed ──────────────────────────
info "B15: only configuration is deployed"
H=$(mktemp -d -t dotfiles_test)
run "$INSTALL" --stow-dir="$REPO" --home="$H" nvim
EXTRA=$(cd "$H/.config/nvim" && find . -type l ! -name '*.lua' ! -name '.stylua.toml')
[[ -z "$EXTRA" ]] && pass "B15: no documentation or metadata linked" || fail "B15: unexpected links: $EXTRA"
cleanup "$H"

printf '\n'
echo "======================================================"
printf 'Bootstrap       PASS=%-3d FAIL=%-3d SKIP=%d\n' "$PASS" "$FAIL" "$SKIP"
echo "======================================================"
[[ $FAIL -eq 0 ]]
