#!/usr/bin/env bash
#
# upgrade.sh — one-button upgrade for _agent_team_work_zone.
#
# Run from anywhere inside your project (or directly from the framework dir):
#
#   bash _agent_team_work_zone/upgrade.sh
#
# Optional argument: --allow-home — upgrade even when this install is in your home folder
# (same as ATWZ_ALLOW_HOME=1). Paths are derived from $0:
#   SCRIPT_DIR  = the _agent_team_work_zone/ directory this file lives in
#   TARGET_DIR  = SCRIPT_DIR  (this install upgrades itself)
#   PROJECT_ROOT = parent of SCRIPT_DIR
#
# What it does:
#   0. If the project root is your home folder: red warning and exit 1 (nothing changed),
#      unless --allow-home or ATWZ_ALLOW_HOME=1 (then no warning).
#   1. Creates a temp dir + EXIT trap so $TMP is always cleaned up.
#   2. Downloads the latest framework from GitHub (main branch) via curl+tar —
#      or, if UPGRADE_SOURCE_DIR is set, uses that local template directory.
#   3. Verifies the download contains a VERSION file.
#   4. Copies the downloaded template into .upgrade/ staging.
#   5. Invokes the migration-chain dispatcher: .upgrade/resources/scripts/upgrade.sh
#   6. $TMP auto-cleaned by EXIT trap.
#
# The dispatcher (step 5) owns bootstrap, staging cleanup, and version writes.
# Any failure in the dispatcher is passed through verbatim — do not suppress it.
#

set -euo pipefail
# --allow-home: upgrade even when this install is in your home folder (no warning).
# Exported as ATWZ_ALLOW_HOME=1 so the scripts run after this one skip their check too.
# No other arguments.
for _arg in "$@"; do
    case "$_arg" in
        --allow-home) export ATWZ_ALLOW_HOME=1 ;;
        *) printf 'Unknown argument: %s\nUsage: bash _agent_team_work_zone/upgrade.sh [--allow-home]\n' "$_arg" >&2; exit 2 ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_DIR="$SCRIPT_DIR"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

REPO_ARCHIVE_URL="${UPGRADE_REPO_URL:-https://github.com/SR-A-W/agent-team-work-zone/archive/refs/heads/main.tar.gz}"
TEMPLATE_PATH_IN_ARCHIVE="agent-team-work-zone-main/claude_code/en/_agent_team_work_zone"

# -------- Minimal inline print helpers (common.sh is in staged source, not here) --------
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    _R=$'\033[0m'; _B=$'\033[1m'; _RED=$'\033[31m'; _GRN=$'\033[32m'; _YLW=$'\033[33m'; _CYN=$'\033[36m'
    # warning colour: mirrors __C_WARN in resources/scripts/migrations/common.sh — keep in sync
    if [ "$(tput colors 2>/dev/null || echo 0)" -ge 256 ] 2>/dev/null; then _WRN=$'\033[1;38;5;202m'; else _WRN=$'\033[1;31m'; fi
else
    _R=""; _B=""; _RED=""; _GRN=""; _YLW=""; _CYN=""; _WRN=""
fi
_header() { printf '%s==================================================%s\n%s  %s%s\n%s==================================================%s\n' "$_B" "$_R" "$_B$_CYN" "$1" "$_R" "$_B" "$_R"; }
_ok()     { printf '%s✓%s %s\n' "$_GRN" "$_R" "$1"; }
_warn()   { printf '%s⚠ %s%s\n' "$_WRN" "$1" "$_R"; }
_err()    { printf '%s✗%s %s\n' "$_RED" "$_R" "$1"; }
_step()   { printf '  → %s\n' "$1"; }

# mirrors home_check in resources/scripts/migrations/common.sh — keep in sync (this script runs
# before the new framework is staged, so it cannot source common.sh)
# home_check <project root> <line 1 (the resolved path is appended)> <line 2> <line 3> <line 4>
# Project root = the home folder? Then its .claude/ is the user-level ~/.claude/. Match: the same
# path after resolving symlinks, or the same directory (-ef); a subfolder of $HOME is fine. On a
# match: print the four lines (bold red when stdout is a terminal and NO_COLOR is unset) and return
# 1, so the caller exits without changing anything. No input is read. ATWZ_ALLOW_HOME=1 (exported by
# --allow-home on the entry points) skips the check and prints nothing; ATWZ_ASSUME_YES does not.
# Returns 0 = go on, 1 = stop. Runs before anything is written.
# Text comes from the caller.
home_check() {
    local root home on="" off=""
    [ "${ATWZ_ALLOW_HOME:-}" = "1" ] && return 0
    [ -n "${HOME:-}" ] || return 0
    root="$(CDPATH= cd -P -- "$1" 2>/dev/null && pwd -P)" || return 0
    home="$(CDPATH= cd -P -- "$HOME" 2>/dev/null && pwd -P)" || return 0
    [ "$root" = "$home" ] || [ "$root" -ef "$home" ] || return 0
    if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then on=$'\033[1;31m'; off=$'\033[0m'; fi
    printf '%s%s%s\n' "$on" "$2$root" "$off" "$on" "$3" "$off" "$on" "$4" "$off" "$on" "$5" "$off"
    return 1
}

# -------- Not the home folder (before anything is created) --------
_hc_text=(
    "⚠ This install is in your home directory: "
    "  Installed here, the project's .claude/ is your user-level ~/.claude/: the framework's settings, hooks and skills apply to every Claude Code session on this machine, and personal skills and agents with the same names are overwritten with no backup."
    "  We strongly recommend a separate directory instead, such as your project directory or a new ~/my-team."
    "  Upgrade stopped. To upgrade here anyway, re-run with --allow-home (or set ATWZ_ALLOW_HOME=1)."
)
home_check "$PROJECT_ROOT" "${_hc_text[@]}" || exit 1

# -------- Temp dir + guaranteed cleanup --------
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

_header "_agent_team_work_zone one-button upgrade"
printf 'Target:       %s\n' "$TARGET_DIR"
printf 'Project root: %s\n' "$PROJECT_ROOT"
echo ""

# -------- Step 1: Get the new framework (download, or a local directory) --------
# UPGRADE_SOURCE_DIR=<dir>: use an already-unpacked new-version template — the
# directory that holds VERSION, resources/ and docs/ (e.g. claude_code/<lang>/
# _agent_team_work_zone of a local checkout). Nothing is downloaded.
if [ -n "${UPGRADE_SOURCE_DIR:-}" ]; then
    _header "Using local framework source"
    if ! EXTRACTED_DIR="$(cd "$UPGRADE_SOURCE_DIR" 2>/dev/null && pwd)"; then
        _err "UPGRADE_SOURCE_DIR is not a directory: $UPGRADE_SOURCE_DIR"
        exit 1
    fi
    if [ "$EXTRACTED_DIR" = "$TARGET_DIR" ]; then
        _err "UPGRADE_SOURCE_DIR points at this install itself: $EXTRACTED_DIR"
        exit 1
    fi
    _ok "Source: $EXTRACTED_DIR"
    echo ""
else
    _header "Downloading latest framework"
    _step "GET $REPO_ARCHIVE_URL"

    if ! curl -fsSL "$REPO_ARCHIVE_URL" | tar xz -C "$TMP"; then
        _err "Download or extraction failed."
        _err "Check your internet connection and that the repo URL is reachable:"
        _err "  $REPO_ARCHIVE_URL"
        exit 1
    fi

    _ok "Downloaded and extracted to $TMP"
    echo ""
    EXTRACTED_DIR="$TMP/$TEMPLATE_PATH_IN_ARCHIVE"
fi

# -------- Step 2: Verify the source looks like a valid framework --------
EXTRACTED_VERSION_FILE="$EXTRACTED_DIR/VERSION"

if [ ! -f "$EXTRACTED_VERSION_FILE" ]; then
    _err "Extracted archive does not contain expected VERSION file."
    _err "  Expected: $EXTRACTED_VERSION_FILE"
    _err "Archive layout may have changed; cannot proceed."
    exit 1
fi

NEW_VERSION="$(tr -d '[:space:]' < "$EXTRACTED_VERSION_FILE")"
_ok "Verified framework $NEW_VERSION at $EXTRACTED_DIR"
echo ""

# -------- Step 3: Populate .upgrade/ staging --------
_header "Staging new framework"
UPGRADE_DIR="$TARGET_DIR/.upgrade"
mkdir -p "$UPGRADE_DIR"
_step "Copying $EXTRACTED_DIR → $UPGRADE_DIR"

if ! cp -r "$EXTRACTED_DIR/." "$UPGRADE_DIR/"; then
    _err "Failed to copy extracted framework into $UPGRADE_DIR"
    _err "Cleaning up partial staging area."
    find "$UPGRADE_DIR" -mindepth 1 ! -name README.md -exec rm -rf {} + 2>/dev/null || true
    exit 1
fi

_ok "Staged $NEW_VERSION into $UPGRADE_DIR"
echo ""

# -------- Step 4: Hand off to migration-chain dispatcher --------
DISPATCHER="$UPGRADE_DIR/resources/scripts/upgrade.sh"

if [ ! -f "$DISPATCHER" ]; then
    _err "Migration dispatcher not found at expected path:"
    _err "  $DISPATCHER"
    _err "The staged archive may be incomplete. Staging area preserved for inspection."
    exit 1
fi

_header "Invoking migration dispatcher"
_step "bash $DISPATCHER"
echo ""

# Dispatcher owns its own output, cleanup, bootstrap, and exit code.
# Exported in case dispatcher or bootstrap reads it from env; dispatcher also re-derives it.
export PROJECT_ROOT
bash "$DISPATCHER"
# $TMP cleaned by EXIT trap after dispatcher returns (or fails).
