#!/usr/bin/env bash
# mobile-skills.sh — install optional Android development skills for Claude Code and Codex
#
# This script is separate from install.sh and is never run automatically.
# Skills are downloaded to ~/.claude/skills/ and ~/.agents/skills/ by the
# android CLI; they are not vendored in this repository.
#
# Prerequisites:
#   - Google's Android CLI installed and authenticated
#   - Claude Code and/or Codex configured
#
# Usage:
#   bash mobile-skills.sh            # install all skills
#   bash mobile-skills.sh --dry-run  # print commands without running them

set -euo pipefail

SKILLS=(
    android-cli
    testing-setup
    android-intent-security
    android-permissions-security
    jetpack-compose-performance
    android-profiler
    anr-audit-and-fix
    edge-to-edge
    adaptive
    r8-analyzer
)

DRY_RUN=false
[[ "${1-}" == "--dry-run" ]] && DRY_RUN=true

if ! command -v android >/dev/null 2>&1; then
    echo "error: android CLI not found in PATH" >&2
    exit 1
fi

echo "Installing ${#SKILLS[@]} Android skills for claude-code and codex..."
$DRY_RUN && echo "(dry-run: no changes will be made)"
echo ""

for skill in "${SKILLS[@]}"; do
    if $DRY_RUN; then
        echo "  [dry] android skills add $skill --agent=claude-code,codex"
    else
        echo "  + $skill"
        android skills add "$skill" --agent=claude-code,codex
    fi
done

echo ""
$DRY_RUN && echo "Dry run complete." || echo "Done. Skills installed to ~/.claude/skills/ and ~/.agents/skills/"
