#!/usr/bin/env bash
# install.sh — dotfiles bootstrap
#
# Deploys dotfile packages via GNU Stow. Never modifies ~/.gitconfig or any file
# outside the declared component targets. Credentials are never written here.
#
# Usage:
#   ./install.sh [OPTIONS] [COMPONENT...]
#
# Components: nvim tmux zsh git (default: nvim tmux zsh)
#
# Options:
#   --dry-run          Preview operations; zero filesystem writes
#   --force            Back up and replace conflicting real files (not symlinks)
#   --stow-dir DIR     Stow source directory (default: script directory)
#   --home DIR         Override home directory (default: $HOME)
#   --no-tpm           Skip tpm clone step
#   --help             Show this help
#
# Safety:
#   - Foreign symlinks (pointing elsewhere) always block installation; use --force
#     only acknowledges real-file conflicts.
#   - Backups are written to ~/.local/state/dotfiles-backup-<timestamp>/ with
#     mode 700. They are never placed inside the repository.
#   - Preflight checks run across ALL selected components before ANY modification.
#   - Dependency installation (brew bundle) is NOT part of this script.

set -euo pipefail

# ---------------------------------------------------------------------------
# Constants and defaults
# ---------------------------------------------------------------------------

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

DRY_RUN=false
FORCE=false
NO_TPM=false
STOW_DIR="$SCRIPT_DIR"
TARGET_HOME="$HOME"
SELECTED_COMPONENTS=()

# Default components (excludes git — optional shared config)
DEFAULT_COMPONENTS=(nvim tmux zsh)

# Component → stow --target mapping
# Associative arrays require bash 4+; macOS ships bash 3.x, so we use two parallel arrays.
COMPONENT_NAMES=(nvim tmux zsh git)
COMPONENT_TARGETS=("$TARGET_HOME/.config/nvim" "$TARGET_HOME/.config/tmux" "$TARGET_HOME" "$TARGET_HOME")

# Backup directory (set at start, shared across all components)
BACKUP_DIR=""
BACKUP_MANIFEST=""

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

info()    { printf '\033[0;34m[info]\033[0m  %s\n' "$*"; }
ok()      { printf '\033[0;32m[ ok ]\033[0m  %s\n' "$*"; }
warn()    { printf '\033[0;33m[warn]\033[0m  %s\n' "$*"; }
err()     { printf '\033[0;31m[err ]\033[0m  %s\n' "$*" >&2; }
die()     { err "$*"; exit 1; }
dry_note(){ $DRY_RUN && printf '\033[0;35m[dry ]\033[0m  %s\n' "$*"; }

target_for_component() {
    local comp="$1"
    local i
    for i in "${!COMPONENT_NAMES[@]}"; do
        if [[ "${COMPONENT_NAMES[$i]}" == "$comp" ]]; then
            # Substitute TARGET_HOME if it was overridden
            echo "${COMPONENT_TARGETS[$i]//$HOME/$TARGET_HOME}"
            return
        fi
    done
    die "Unknown component: $comp"
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run)       DRY_RUN=true ;;
            --force)         FORCE=true ;;
            --no-tpm)        NO_TPM=true ;;
            --stow-dir=*)    STOW_DIR="${1#*=}" ;;
            --stow-dir)      STOW_DIR="${2:?--stow-dir requires a path}"; shift ;;
            --home=*)        TARGET_HOME="${1#*=}" ;;
            --home)          TARGET_HOME="${2:?--home requires a path}"; shift ;;
            --help|-h)
                grep '^#' "$0" | sed 's/^# \?//' | sed '/^!/d'
                exit 0 ;;
            -*)  die "Unknown option: $1" ;;
            *)   SELECTED_COMPONENTS+=("$1") ;;
        esac
        shift
    done

    [[ ${#SELECTED_COMPONENTS[@]} -eq 0 ]] && SELECTED_COMPONENTS=("${DEFAULT_COMPONENTS[@]}")

    # Validate component names
    local comp
    for comp in "${SELECTED_COMPONENTS[@]}"; do
        local valid=false
        for name in "${COMPONENT_NAMES[@]}"; do
            [[ "$comp" == "$name" ]] && valid=true && break
        done
        $valid || die "Unknown component: '$comp'. Valid: ${COMPONENT_NAMES[*]}"
    done
}

# ---------------------------------------------------------------------------
# Prerequisite checks (dry-run safe — no filesystem writes)
# ---------------------------------------------------------------------------

check_prereqs() {
    local missing=()
    command -v stow >/dev/null 2>&1 || missing+=("stow")
    command -v git  >/dev/null 2>&1 || missing+=("git")

    [[ ${#missing[@]} -gt 0 ]] && die "Missing required tools: ${missing[*]}. Run: brew bundle install"

    local stow_ver
    stow_ver="$(stow --version 2>&1 | head -1)"
    info "Using $stow_ver"

    [[ -d "$STOW_DIR" ]] || die "Stow source directory not found: $STOW_DIR"
    [[ -d "$TARGET_HOME" ]] || die "Home directory not found: $TARGET_HOME"

    # Validate target directory is not an unexpected symlink
    local comp target
    for comp in "${SELECTED_COMPONENTS[@]}"; do
        target="$(target_for_component "$comp")"
        if [[ -L "$target" ]]; then
            die "Target directory $target is a symlink (unexpected). Investigate before proceeding."
        fi
    done
}

# ---------------------------------------------------------------------------
# Classify a path at the target location
#   Returns one of: absent | correct_stow | foreign_symlink | broken_symlink |
#                   real_file | real_directory
# ---------------------------------------------------------------------------

classify_target() {
    local path="$1"
    local expected_source="$2"   # absolute path to source file in stow dir

    if [[ ! -e "$path" && ! -L "$path" ]]; then
        echo "absent"
    elif [[ -L "$path" ]]; then
        local resolved
        resolved="$(readlink -f "$path" 2>/dev/null)" || { echo "broken_symlink"; return; }
        if [[ "$resolved" == "$expected_source" ]]; then
            echo "correct_stow"
        else
            echo "foreign_symlink"
        fi
    elif [[ -d "$path" ]]; then
        echo "real_directory"
    else
        echo "real_file"
    fi
}

# ---------------------------------------------------------------------------
# Enumerate files a stow package would deploy, respecting .stow-local-ignore.
# Prints relative paths (relative to package root), one per line.
# ---------------------------------------------------------------------------

enumerate_package_files() {
    local pkg_dir="$1"
    local ignore_file="$pkg_dir/.stow-local-ignore"

    # Build ignore patterns
    local -a ignore_pats=()
    if [[ -f "$ignore_file" ]]; then
        while IFS= read -r line; do
            [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
            ignore_pats+=("$line")
        done < "$ignore_file"
    else
        # Stow defaults (applied when no local ignore file exists)
        ignore_pats=('^\.#.*$' '^\#.*\#$' '.*~$' '^\..*\.orig$' '^\..*\.sw.?$'
                     '^\.svn$' '^\.git$' '^\.gitignore$' '^\.gitattributes$'
                     '^\.gitmodules$' '^Makefile$' '^README$' '^README\.md$'
                     '^\.stow-local-ignore$')
    fi

    _enumerate_recursive "$pkg_dir" "$pkg_dir" "${ignore_pats[@]+"${ignore_pats[@]}"}"
}

_enumerate_recursive() {
    local pkg_root="$1"
    local current_dir="$2"
    shift 2
    local -a pats=("$@")

    local entry
    for entry in "$current_dir"/.[!.]* "$current_dir"/*; do
        [[ -e "$entry" || -L "$entry" ]] || continue
        local base
        base="$(basename "$entry")"

        # Check against ignore patterns
        local ignored=false
        local pat
        for pat in "${pats[@]+"${pats[@]}"}"; do
            if [[ "$base" =~ $pat ]]; then
                ignored=true
                break
            fi
        done
        $ignored && continue

        if [[ -d "$entry" && ! -L "$entry" ]]; then
            _enumerate_recursive "$pkg_root" "$entry" "${pats[@]+"${pats[@]}"}"
        else
            echo "${entry#$pkg_root/}"
        fi
    done
}

# ---------------------------------------------------------------------------
# Preflight: check a single component for conflicts.
# Returns 0 if clean, 1 if blocking conflicts exist.
# Populates CONFLICT_REAL_FILES and CONFLICT_BLOCKING arrays (global).
# ---------------------------------------------------------------------------

CONFLICT_REAL_FILES=()   # real files that --force can resolve
CONFLICT_BLOCKING=()     # foreign/broken symlinks — always block

preflight_component() {
    local comp="$1"
    local pkg_dir="$STOW_DIR/$comp"
    local target
    target="$(target_for_component "$comp")"

    [[ -d "$pkg_dir" ]] || { warn "Package directory not found: $pkg_dir (skipping)"; return 0; }

    local rel_path
    while IFS= read -r rel_path; do
        [[ -z "$rel_path" ]] && continue
        local src="$pkg_dir/$rel_path"
        local dst="$target/$rel_path"
        local src_abs
        src_abs="$(cd "$(dirname "$src")" && pwd -P)/$(basename "$src")"

        local classification
        classification="$(classify_target "$dst" "$src_abs")"

        case "$classification" in
            absent|correct_stow)
                ;; # no conflict
            real_file)
                CONFLICT_REAL_FILES+=("$comp:$dst")
                ;;
            real_directory)
                # A file in the stow package maps to a path that is a real directory on disk.
                # Backing up and removing the directory could destroy unmanaged files inside it.
                # Treat as blocking — requires manual investigation.
                CONFLICT_BLOCKING+=("$comp:$dst (directory at file path — investigate before proceeding)")
                ;;
            foreign_symlink)
                CONFLICT_BLOCKING+=("$comp:$dst (symlink → $(readlink "$dst" 2>/dev/null))")
                ;;
            broken_symlink)
                CONFLICT_BLOCKING+=("$comp:$dst (broken symlink → $(readlink "$dst" 2>/dev/null))")
                ;;
        esac
    done < <(enumerate_package_files "$pkg_dir")
}

# ---------------------------------------------------------------------------
# Full preflight across all selected components (before any modification)
# ---------------------------------------------------------------------------

run_preflight() {
    info "Running preflight checks across all components: ${SELECTED_COMPONENTS[*]}"
    local comp
    for comp in "${SELECTED_COMPONENTS[@]}"; do
        preflight_component "$comp"
    done

    local ok=true

    if [[ ${#CONFLICT_BLOCKING[@]} -gt 0 ]]; then
        err "Blocking conflicts found (foreign or broken symlinks):"
        local item
        for item in "${CONFLICT_BLOCKING[@]}"; do
            err "  $item"
        done
        err "Investigate these symlinks before proceeding. Installation aborted."
        ok=false
    fi

    if [[ ${#CONFLICT_REAL_FILES[@]} -gt 0 ]]; then
        if $FORCE; then
            warn "Real-file conflicts will be backed up and replaced (--force active):"
            local item
            for item in "${CONFLICT_REAL_FILES[@]}"; do
                warn "  ${item#*:}"
            done
        elif $DRY_RUN; then
            warn "Real-file conflicts found (dry-run: would require --force to proceed):"
            local item
            for item in "${CONFLICT_REAL_FILES[@]}"; do
                warn "  ${item#*:} — would be backed up"
            done
        else
            err "Real-file conflicts found. Re-run with --force to back them up:"
            local item
            for item in "${CONFLICT_REAL_FILES[@]}"; do
                err "  ${item#*:}"
            done
            ok=false
        fi
    fi

    $ok || exit 1
    info "Preflight complete — no blocking conflicts"
}

# ---------------------------------------------------------------------------
# Backup a path (creates backup dir on first call)
# ---------------------------------------------------------------------------

init_backup_dir() {
    if [[ -z "$BACKUP_DIR" ]]; then
        local ts
        ts="$(date '+%Y%m%d-%H%M%S')"
        BACKUP_DIR="${XDG_STATE_HOME:-$TARGET_HOME/.local/state}/dotfiles-backup-$ts"
        BACKUP_MANIFEST="$BACKUP_DIR/MANIFEST"
        if ! $DRY_RUN; then
            mkdir -p "$BACKUP_DIR"
            chmod 700 "$BACKUP_DIR"
            touch "$BACKUP_MANIFEST"
            _write_restore_script "$BACKUP_DIR" "$BACKUP_MANIFEST"
        fi
        info "Backup directory: $BACKUP_DIR"
    fi
}

_write_restore_script() {
    local backup_dir="$1" manifest="$2"
    local restore_script="$backup_dir/restore.sh"
    # TARGET_HOME is expanded at write time so path stripping works on any machine.
    cat > "$restore_script" << RESTORE_EOF
#!/usr/bin/env bash
# restore.sh — generated by install.sh on $(date)
# Restores files backed up before this dotfiles installation.
# Review MANIFEST before running. Files that already exist are NOT overwritten.

MANIFEST='${manifest}'
BACKUP_DIR='${backup_dir}'
INSTALL_HOME='${TARGET_HOME}'

echo "Restoring from: \$BACKUP_DIR"
echo ""

STATUS=0
while IFS= read -r path; do
    [[ -z "\$path" ]] && continue
    rel="\${path#\${INSTALL_HOME}/}"
    src="\$BACKUP_DIR/\$rel"

    if [[ ! -e "\$src" && ! -L "\$src" ]]; then
        echo "SKIP (backup copy not found): \$src"
        STATUS=1
        continue
    fi

    if [[ -e "\$path" || -L "\$path" ]]; then
        echo "CONFLICT (already exists — not overwriting): \$path"
        echo "  Backup copy: \$src"
        echo "  To force:    cp -a '\$src' '\$path'"
        STATUS=1
        continue
    fi

    mkdir -p "\$(dirname "\$path")"
    cp -a "\$src" "\$path"
    echo "Restored: \$path"
done < "\$MANIFEST"

echo ""
[[ \$STATUS -eq 0 ]] && echo "All files restored." || echo "Some files need manual attention (see CONFLICT lines above)."
exit \$STATUS
RESTORE_EOF
    chmod 700 "$restore_script"
}

backup_path() {
    local src="$1"
    init_backup_dir

    local rel="${src#$TARGET_HOME/}"
    local dest="$BACKUP_DIR/$rel"

    if $DRY_RUN; then
        dry_note "Would backup: $src → $dest"
        return
    fi

    mkdir -p "$(dirname "$dest")"
    # Use cp -a to preserve metadata; then remove original
    cp -a "$src" "$dest"
    chmod -R go= "$BACKUP_DIR"   # restrict permissions on newly added backup content
    rm -rf "$src"
    echo "$src" >> "$BACKUP_MANIFEST"
    ok "Backed up: $src"
}

# ---------------------------------------------------------------------------
# Back up all real-file conflicts identified in preflight
# ---------------------------------------------------------------------------

resolve_real_file_conflicts() {
    [[ ${#CONFLICT_REAL_FILES[@]} -eq 0 ]] && return
    $FORCE || return 0  # dry-run without --force: nothing to back up, keep previewing

    info "Backing up conflicting files..."
    local entry
    for entry in "${CONFLICT_REAL_FILES[@]}"; do
        local path="${entry#*:}"
        backup_path "$path"
    done
}

# ---------------------------------------------------------------------------
# Ensure target directory exists (creates real directory, not symlink)
# ---------------------------------------------------------------------------

ensure_target_dir() {
    local dir="$1"
    if [[ -L "$dir" ]]; then
        die "Target directory $dir is a symlink. Refusing to stow into a symlink target."
    fi
    if [[ ! -d "$dir" ]]; then
        if $DRY_RUN; then
            dry_note "Would create directory: $dir"
        else
            mkdir -p "$dir"
            info "Created: $dir"
        fi
    fi
}

# ---------------------------------------------------------------------------
# Stow a single component
# ---------------------------------------------------------------------------

stow_component() {
    local comp="$1"
    local target
    target="$(target_for_component "$comp")"
    local pkg_dir="$STOW_DIR/$comp"

    [[ -d "$pkg_dir" ]] || { warn "Package directory not found: $pkg_dir (skipping)"; return; }

    ensure_target_dir "$target"

    # In dry-run mode, stow --no requires the target directory to already exist.
    # If the target doesn't exist yet (it would be created in a real run), enumerate
    # planned operations manually rather than invoking stow against a missing dir.
    if $DRY_RUN && [[ ! -d "$target" ]]; then
        dry_note "Target directory does not yet exist: $target (would be created before stowing)"
        dry_note "Files that would be linked in $comp:"
        enumerate_package_files "$pkg_dir" | while IFS= read -r rel; do
            dry_note "  LINK: $target/$rel => $pkg_dir/$rel"
        done
        return
    fi

    local stow_opts=(--dir="$STOW_DIR" --target="$target" --no-folding)
    $DRY_RUN && stow_opts+=(--no)
    stow_opts+=(--verbose "$comp")

    if $DRY_RUN; then
        dry_note "stow ${stow_opts[*]}"
        stow "${stow_opts[@]}" 2>&1 | sed "s/^/  [dry] /" || true
    else
        stow "${stow_opts[@]}" 2>&1
        ok "Stowed: $comp → $target"
    fi
}

# ---------------------------------------------------------------------------
# Remove links left behind by files that no longer exist in the nvim package.
# Stow cannot do this once the source files are gone. A link is removed only if
# it is dangling AND points at its own path inside this package; real files,
# working links and links to anywhere else are never touched.
# ---------------------------------------------------------------------------

prune_stale_nvim_links() {
    local target pkg_abs link rel dest prefix dir
    target="$(target_for_component nvim)"
    [[ -d "$target" && -d "$STOW_DIR/nvim" ]] || return 0
    pkg_abs="$(cd "$STOW_DIR/nvim" && pwd -P)"

    while IFS= read -r link; do
        [[ -e "$link" ]] && continue
        rel="${link#"$target"/}"
        dest="$(readlink "$link")"
        prefix="${dest%/"$rel"}"
        [[ "$prefix" != "$dest" ]] || continue
        prefix="$(cd "$(dirname "$link")" && cd "$prefix" 2>/dev/null && pwd -P)" || continue
        [[ "$prefix" == "$pkg_abs" ]] || continue

        if $DRY_RUN; then
            dry_note "Would remove stale link: $link"
            continue
        fi
        rm "$link"
        info "Removed stale link: $link"
        dir="$(dirname "$link")"
        while [[ "$dir" != "$target" ]] && rmdir "$dir" 2>/dev/null; do
            dir="$(dirname "$dir")"
        done
    done < <(find "$target" -type l)
}

# ---------------------------------------------------------------------------
# Post-install step: deploy nvim-pack-lock.json (not managed by stow)
# Deployed as a regular file so that plugin updates never modify the repository.
# ---------------------------------------------------------------------------

deploy_nvim_lock() {
    local src="$STOW_DIR/nvim/nvim-pack-lock.json"
    local target
    target="$(target_for_component nvim)"
    local dst="$target/nvim-pack-lock.json"

    if [[ -e "$target/lazy-lock.json" ]]; then
        warn "Found $target/lazy-lock.json from the previous lazy.nvim setup."
        warn "  It is no longer used. Left in place; delete it when you no longer need it."
    fi

    [[ -f "$src" ]] || { warn "nvim-pack-lock.json not found in stow source; skipping"; return; }

    if [[ -L "$dst" ]]; then
        warn "$dst is a symlink; plugin updates would write through it."
        warn "  To fix:  rm '$dst' && cp '$src' '$dst'"
        return
    fi

    if [[ -e "$dst" ]]; then
        if diff -q "$src" "$dst" >/dev/null 2>&1; then
            info "nvim-pack-lock.json matches pinned baseline — no action needed"
        else
            warn "nvim-pack-lock.json exists and DIFFERS from tracked baseline"
            warn "  Live (in use): $dst"
            warn "  Baseline:      $src"
            warn "  To restore pinned versions:  cp '$src' '$dst'"
            warn "    then in a new Neovim:      :packupdate ++offline ++lockfile   (:w accepts)"
            warn "  To update baseline from live: cp '$dst' '$src'"
        fi
        return
    fi

    if $DRY_RUN; then
        dry_note "Would copy nvim-pack-lock.json: $src → $dst (file absent; would deploy baseline)"
    else
        cp "$src" "$dst"
        ok "Deployed nvim-pack-lock.json (pinned plugin versions)"
    fi
}

# ---------------------------------------------------------------------------
# Optional: clone tpm if absent
# ---------------------------------------------------------------------------

ensure_tpm() {
    $NO_TPM && return
    local tpm_dir="$TARGET_HOME/.tmux/plugins/tpm"
    if [[ -d "$tpm_dir" ]]; then
        ok "tpm already installed at $tpm_dir"
        return
    fi
    if $DRY_RUN; then
        dry_note "Would clone tpm to $tpm_dir"
        return
    fi
    info "Cloning tpm..."
    git clone --depth 1 https://github.com/tmux-plugins/tpm "$tpm_dir"
    ok "tpm cloned. Open tmux and press <prefix> I to install plugins."
}

# ---------------------------------------------------------------------------
# Rollback: restore backed-up files using the manifest
# ---------------------------------------------------------------------------

print_rollback_instructions() {
    [[ -n "$BACKUP_DIR" && -d "$BACKUP_DIR" ]] || return 0
    local restore_script="$BACKUP_DIR/restore.sh"
    printf '\n'
    info "To roll back this installation:"
    echo "  1. Unstow each component:"
    local comp target
    for comp in "${SELECTED_COMPONENTS[@]}"; do
        target="$(target_for_component "$comp")"
        echo "       stow --dir='$STOW_DIR' --target='$target' --no-folding -D '$comp'"
    done
    echo "  2. Review backed-up files: cat '$BACKUP_MANIFEST'"
    echo "  3. Run restore script (checks for conflicts before overwriting):"
    echo "       bash '$restore_script'"
    echo "     Existing files are reported as CONFLICT and not overwritten."
    echo "     Force-restore a specific file: cp -a '<backup-copy>' '<original-path>'"
    printf '\n'
    warn "Rollback does not undo changes made AFTER installation (e.g., Neovim plugin updates)."
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

_on_exit() {
    local exit_code=$?
    [[ $exit_code -ne 0 ]] || return 0
    [[ -n "$BACKUP_DIR" && -d "$BACKUP_DIR" ]] || return 0
    printf '\n'
    err "Installation failed (exit $exit_code). Files were backed up before the failure."
    print_rollback_instructions
}

main() {
    parse_args "$@"
    trap _on_exit EXIT

    printf '\n'
    info "dotfiles install.sh"
    info "Stow dir : $STOW_DIR"
    info "Home dir : $TARGET_HOME"
    info "Components: ${SELECTED_COMPONENTS[*]}"
    $DRY_RUN && warn "DRY RUN — no filesystem changes will be made"
    printf '\n'

    check_prereqs

    # Preflight across all components before touching anything
    run_preflight

    # Resolve conflicts (back up real files) only after full preflight passes
    resolve_real_file_conflicts

    # Stow each component
    local comp
    for comp in "${SELECTED_COMPONENTS[@]}"; do
        info "Deploying: $comp"
        [[ "$comp" == nvim ]] && prune_stale_nvim_links
        stow_component "$comp"
    done

    # Post-install steps
    if [[ " ${SELECTED_COMPONENTS[*]} " == *" nvim "* ]]; then
        deploy_nvim_lock
    fi
    if [[ " ${SELECTED_COMPONENTS[*]} " == *" tmux "* ]]; then
        ensure_tpm
    fi

    printf '\n'
    if $DRY_RUN; then
        ok "Dry run complete — no changes made"
    else
        ok "Installation complete"
        print_rollback_instructions
        printf '\n'
        info "Next steps:"
        if [[ " ${SELECTED_COMPONENTS[*]} " == *" nvim "* ]]; then
            echo "  • Open Neovim — plugins install at their pinned versions; run :checkhealth config"
        fi
        if [[ " ${SELECTED_COMPONENTS[*]} " == *" tmux "* ]]; then
            echo "  • Open tmux and press <prefix> I to install tpm plugins (including catppuccin)"
        fi
        if [[ " ${SELECTED_COMPONENTS[*]} " == *" zsh "* ]]; then
            echo "  • Copy zsh/.zprofile.local.example to ~/.zprofile.local and add machine-specific config"
        fi
        if [[ " ${SELECTED_COMPONENTS[*]} " == *" git "* ]]; then
            echo "  • Add to ~/.gitconfig:  [include]"
            echo "                              path = ~/.gitconfig.shared"
        fi
    fi
}

main "$@"
