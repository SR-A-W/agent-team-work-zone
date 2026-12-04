#!/usr/bin/env bash
#
# session_end_final_checkpoint.sh — fires on SessionEnd hook
#
# Purpose: log the state of the exiting session (lead or teammate) for diagnostics.
# Note: at SessionEnd the skill cannot actually run — context is already winding
# down. This script only logs and records pending flags. Real checkpoints must
# happen via the TeammateIdle trigger chain while the session is still active.
#
# Input (stdin JSON): session_id / hook_event_name / cwd
# Output: stdout empty (cannot inject context post-exit)
# Return: exit 0

set -uo pipefail

payload=$(cat)

# Windows (Git Bash): the installer puts jq.exe in <project>/.claude/bin; add it to PATH here. This is in the
# script, not in the hook command, because install and upgrade replace the hook commands from the template when
# they merge settings. Linux/macOS normally have no such directory, so nothing happens there.
_atwz_add_bin() { # _atwz_add_bin <project dir>
    [ -d "$1/.claude/bin" ] || return 0
    case "$(uname -s 2>/dev/null)" in
        MINGW*|MSYS*|CYGWIN*) PATH="/usr/bin:$1/.claude/bin:$PATH" ;;
        *) PATH="$1/.claude/bin:$PATH" ;;
    esac
}
_atwz_d="${CLAUDE_PROJECT_DIR:-$PWD}"
command -v cygpath >/dev/null 2>&1 && _atwz_d=$(cygpath -u -- "$_atwz_d" 2>/dev/null || printf '%s' "$_atwz_d")
_atwz_add_bin "$_atwz_d"

# Infer session type and workstation from cwd
cwd=""
if command -v jq >/dev/null 2>&1; then
    cwd=$(echo "$payload" | jq -r '.cwd // empty' 2>/dev/null)
fi
[ -z "$cwd" ] && cwd="$PWD"

# Find project root
project_root="${CLAUDE_PROJECT_DIR:-}"
[ -n "$project_root" ] && command -v cygpath >/dev/null 2>&1 && project_root=$(cygpath -u -- "$project_root" 2>/dev/null || printf '%s' "$project_root")
if [ -z "$project_root" ] || [ ! -d "$project_root/_agent_team_work_zone" ]; then
    project_root="$cwd"
    # On Windows the cwd is written C:\a\b: turn it into C:/a/b first. The loop stops when the parent no longer changes (/ or C:/) or is "." (an all-backslash or relative path)
    case "$project_root" in [A-Za-z]:\\*) project_root=${project_root//\\//} ;; esac
    while [ ! -d "$project_root/_agent_team_work_zone" ]; do
        _parent=$(dirname "$project_root")
        { [ "$_parent" = "$project_root" ] || [ "$_parent" = . ]; } && break
        project_root=$_parent
    done
    command -v jq >/dev/null 2>&1 || _atwz_add_bin "$project_root"
fi

[ -d "$project_root/_agent_team_work_zone" ] || exit 0

# Record session end timestamp to log (optional diagnostic)
log_dir="$project_root/_agent_team_work_zone/.hook_logs"
mkdir -p "$log_dir" 2>/dev/null || true

timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
echo "$timestamp SessionEnd cwd=$cwd" >> "$log_dir/session_end.log" 2>/dev/null || true

# Note: as of v0.2.3 automatic checkpointing is handled by teammate_idle_checkpoint.sh
# (TeammateIdle + exit 2 gate) while the session is still active; at SessionEnd the
# context is already winding down and skills cannot run, so we no longer scan for the
# old .checkpoint_pending flag (that mechanism is retired) — just keep the timestamp log.

exit 0
