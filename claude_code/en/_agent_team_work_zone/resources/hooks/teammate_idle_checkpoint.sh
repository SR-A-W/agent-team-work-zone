#!/usr/bin/env bash
#
# teammate_idle_checkpoint.sh — TeammateIdle hook (fires in the LEAD session)
#
# Gate on the time /checkpoint records in working-context.md (mtime for the /remote-collab
# watcher) + exit 2 to force a checkpoint.
#
#   When a teammate finishes a turn and is about to go idle, this hook fires in the
#   lead session with the teammate's name in the payload. It locates that teammate's
#   working-context.md and decides based on "how long since the last save":
#     - Last save < N minutes ago (default 15)  → exit 0, let it go idle.
#     - Last save >= N minutes ago              → write "run /checkpoint" to stderr + exit 2.
#         exit 2 BLOCKS that teammate's idle and feeds the stderr straight to it,
#         forcing one more turn before idle = it runs a real /checkpoint. The checkpoint
#         overwrites working-context.md → its mtime refreshes → next idle the gate sees
#         it as fresh → exit 0, and the loop brakes itself.
#
# Why this path ALSO works for in-process teammates (the old flag + UserPromptSubmit
# chain never did): this hook acts entirely on the WRITE side (TeammateIdle, whose
# payload carries the teammate identity). The exit-2 stderr is delivered by Claude Code
# directly to the idling teammate — it never touches the READ side (UserPromptSubmit,
# whose payload carries no identity, and where in-process cwd = project root so you
# cannot tell who is who). That sidesteps the old "read side can't identify the
# in-process teammate" dead end entirely.
#
# Safety rules:
#   - NEVER emit invalid JSON: TeammateIdle does not support hookSpecificOutput/
#     additionalContext (emitting it errors with "Invalid input"). This hook uses
#     stderr + exit codes only.
#   - ANY uncertainty (no name / no workstation / stat failure / no jq / no mtime)
#     → exit 0 silently. Never block the teammate.
#   - Hard safety cap: a consecutive-nudge limit (so a teammate that keeps ignoring
#     the reminder — mtime stays old → endless exit 2 — does not get wedged).
#
# Input (stdin JSON): session_id / cwd / teammate_name / team_name / ...
#   (On CC >= 2.1.178 each session auto-creates a unique session-level team, so the payload's
#    team_name looks like "session-<id>" and NO LONGER maps to a disk workstation like
#    "architect_team"; workstation addressing therefore derives from teammate_name — see the
#    three-tier addressing below.)
# Output: empty stdout; stderr only when nudging; exit 0 (pass) or exit 2 (force checkpoint).
# Wired in: hooks.TeammateIdle of .claude/settings.json
#
# See Rule 13

set -uo pipefail

# ---- Tunables ----
CHECKPOINT_INTERVAL_SEC=900   # N = 15 minutes (set by user 2026-06-11: 10 min fired too
                              #                  often / cost too many tokens; 15 min
                              #                  balances "max accidental loss" vs token cost)
MAX_CONSECUTIVE_NUDGES=3      # Hard safety cap on consecutive force-checkpoints (anti-loop)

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

# No jq → cannot parse payload → pass (don't block on uncertainty)
command -v jq >/dev/null 2>&1 || exit 0

# Debug: dump payload to a temp log (uncomment when investigating hook schema)
# echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $payload" >> /tmp/teammate_idle_hook.log

# ---- subagent guard (the mechanical primary defense) ----
# The TeammateIdle payload carries agent_id ONLY when the hook fires inside a subagent call
# (official hook docs: "present only inside a subagent call"). A teammate's subagent must
# never be forced to checkpoint the parent teammate's workstation — exit early, before any
# teammate-targeted logic runs. Fail-open is preserved: no agent_id → normal teammate path.
agent_id=$(echo "$payload" | jq -r '.agent_id // empty' 2>/dev/null)
[ -n "$agent_id" ] && exit 0   # fired inside a subagent call — not a resident teammate; never nudge it

teammate_name=$(echo "$payload" | jq -r '.teammate_name // .teammate // .agent_name // .name // empty' 2>/dev/null)
cwd=$(echo "$payload" | jq -r '.cwd // empty' 2>/dev/null)
[ -z "$cwd" ] && cwd="$PWD"

# No teammate identity → pass
[ -n "$teammate_name" ] || exit 0

# Locate the project root (the dir containing _agent_team_work_zone/). Prefer CLAUDE_PROJECT_DIR
# — set by Claude Code, stable for the whole session, does NOT drift with cd (per the docs:
# cwd changes via cd commands, CLAUDE_PROJECT_DIR stays put). If it's unset or has no
# workstation root under it, fall back to walking up from cwd (cwd may be a subdirectory,
# e.g. claude_code/). If both fail → pass; never block.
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

# Locate the teammate's workstation — three-tier addressing (CC >= 2.1.178 adaptation):
#   T1 (compat fallback): if the payload team_name is given and its workstation actually
#       exists → use it. On CC >= 2.1.178 team_name is "session-<id>" with no such workstation
#       → falls through to T2; T1 is kept only for older CC (team_name="architect_team" pins exactly).
#   T2 (new primary path): derive the workstation name "${name%%-*}_team" from teammate_name.
#       The new naming convention is "<slug>-<role>" where slug = workstation name minus _team,
#       a single token (no hyphen); so "${name%%-*}" recovers the slug and "${slug}_team" is its
#       workstation. e.g. "architect-reviewer" → "architect_team".
#       (Old hyphen-less names like "Fixer": derived "Fixer_team" usually does not exist → T3.)
#   T3 (legacy-name fallback): glob all *_team/ workstations that contain this teammate.
#       Exactly 1 match → use it; 0 or >1 → exit 0, do NOT guess (fixes the old bug where a
#       same-name teammate across teams was misresolved by taking the alphabetical-first glob hit).
team_name=$(echo "$payload" | jq -r '.team_name // empty' 2>/dev/null)
teammate_ws=""
# T1: exact hit via payload team_name (older CC compat)
if [ -n "$team_name" ] && [ -d "$project_root/_agent_team_work_zone/${team_name}/teammates/${teammate_name}" ]; then
    teammate_ws="$project_root/_agent_team_work_zone/${team_name}/teammates/${teammate_name}"
fi
# T2: derive workstation from name (new primary path)
if [ -z "$teammate_ws" ]; then
    derived_team="${teammate_name%%-*}_team"
    if [ -d "$project_root/_agent_team_work_zone/${derived_team}/teammates/${teammate_name}" ]; then
        teammate_ws="$project_root/_agent_team_work_zone/${derived_team}/teammates/${teammate_name}"
    fi
fi
# T3: glob fallback, only adopt a UNIQUE hit (>1 ambiguity → don't guess)
if [ -z "$teammate_ws" ]; then
    match_count=0
    glob_ws=""
    for team_dir in "$project_root"/_agent_team_work_zone/*_team/; do
        [ -d "$team_dir" ] || continue
        if [ -d "${team_dir}teammates/${teammate_name}" ]; then
            glob_ws="${team_dir}teammates/${teammate_name}"
            match_count=$((match_count + 1))
        fi
    done
    # adopt only on a unique hit; 0 or >1 (cross-team same-name ambiguity) → pass
    [ "$match_count" -eq 1 ] && teammate_ws="$glob_ws"
fi
# No workstation found (or ambiguous) → pass
[ -n "$teammate_ws" ] || exit 0

wc_file="$teammate_ws/working-context.md"
nudge_file="$teammate_ws/.checkpoint_nudge_count"

# ---- Gate: the time recorded by atwz_checkpoint_write.sh ----
# /checkpoint ends with atwz_checkpoint_write.sh finish, which writes the line
#   <!-- checkpoint written by atwz_checkpoint_write.sh; epoch=<seconds> -->
# near the top of working-context.md. That time is the reference: a file merely being written
# (by hand, half-finished, wrong structure) no longer counts as a checkpoint.
# Transition, so a hook installed before the script never wedges anyone:
#   (a) <project root>/_agent_team_work_zone/resources/scripts/atwz_checkpoint_write.sh not installed
#       → the old rule: working-context.md mtime;
#   (b) installed, but the file has no epoch line (hand-written old format) → mtime too, and the
#       reminder adds "use begin/finish next time";
#   (c) epoch line present → the epoch.
# Exception: names ending in -remotewatch (the /remote-collab watcher). Its check script appends
# a line to working-context.md every round, and that is its checkpoint; it keeps the mtime rule,
# otherwise it would be reminded every round.
# Linux uses stat -c %Y; BSD/macOS fallback stat -f %m
wc_mtime=""
if [ -f "$wc_file" ]; then
    wc_mtime=$(stat -c %Y "$wc_file" 2>/dev/null || stat -f %m "$wc_file" 2>/dev/null || echo "")
fi
case "$wc_mtime" in (''|*[!0-9]*) wc_mtime="" ;; esac
wc_epoch=""
if [ -f "$wc_file" ]; then
    wc_epoch=$(head -n 5 "$wc_file" 2>/dev/null | sed -n 's/^<!-- checkpoint written by atwz_checkpoint_write\.sh; epoch=\([0-9][0-9]*\) -->.*$/\1/p' | head -n 1)
fi
installed_writer="$project_root/_agent_team_work_zone/resources/scripts/atwz_checkpoint_write.sh"
hint_script=0
if [ ! -f "$installed_writer" ]; then
    by_mtime=1                       # (a) script not installed yet → the old mtime rule
elif [ -z "$wc_epoch" ]; then
    by_mtime=1                       # (b) installed, but the file has no epoch line → mtime, plus a hint
    hint_script=1
else
    by_mtime=0                       # (c) epoch line present → use it
fi
case "$teammate_name" in (*-remotewatch) by_mtime=1; hint_script=0 ;; esac
# A missing file is judged as before: pass (only the epoch rule may count from .started alone)
[ "$by_mtime" -eq 1 ] && [ -z "$wc_mtime" ] && exit 0

# ---- Post-spawn grace: reference time = the LATER of the last checkpoint time (above) and
# .started mtime. Step 0 of every spawn/reactivate prompt has the teammate write
# teammates/<name>/.started, so right after a (re)spawn the old working-context.md does not
# trigger an immediate nudge. This keeps the bound on unsaved work: right after a respawn the
# teammate's whole state IS working-context.md (nothing unsaved predates .started), so
# "time since the later of last save / this spawn" is exactly the window of work at risk —
# it is nudged at its first idle N minutes after spawn unless it checkpointed meanwhile.
# .started absent (legacy workstation) / unreadable / non-numeric → ref is the last checkpoint
# time alone. A stale .started from an earlier spawn is older than that → no effect.
if [ "$by_mtime" -eq 1 ]; then
    last_save="$wc_mtime"
else
    last_save="$wc_epoch"
fi
ref_mtime="$last_save"
started_file="$teammate_ws/.started"
if [ -f "$started_file" ]; then
    started_mtime=$(stat -c %Y "$started_file" 2>/dev/null || stat -f %m "$started_file" 2>/dev/null || echo "")
    case "$started_mtime" in
        (''|*[!0-9]*) ;;
        (*) if [ -z "$ref_mtime" ] || [ "$started_mtime" -gt "$ref_mtime" ]; then ref_mtime="$started_mtime"; fi ;;
    esac
fi
# Nothing to compare against (no file / no time / no .started) → pass
[ -n "$ref_mtime" ] || exit 0

now_epoch=$(date -u +%s)
age=$((now_epoch - ref_mtime))
# A recorded time later than now (clock trouble) counts as just written.
[ "$age" -lt 0 ] && age=0

if [ "$age" -lt "$CHECKPOINT_INTERVAL_SEC" ]; then
    # fresh: last save < N minutes ago. Let it idle and clear the nudge counter
    # (the loop has braked).
    rm -f "$nudge_file" 2>/dev/null || true
    exit 0
fi

# ---- stale: last save >= N minutes ago, need to force a checkpoint ----

# Hard safety cap: if a teammate keeps ignoring the nudge (gets the reminder but does
# not run /checkpoint, so mtime stays old), don't wedge it with endless exit 2 — once
# the cap is reached, give up forcing, let it idle, reset the counter.
nudge_count=0
[ -f "$nudge_file" ] && nudge_count=$(cat "$nudge_file" 2>/dev/null || echo 0)
case "$nudge_count" in (''|*[!0-9]*) nudge_count=0 ;; esac

if [ "$nudge_count" -ge "$MAX_CONSECUTIVE_NUDGES" ]; then
    rm -f "$nudge_file" 2>/dev/null || true
    # echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) give up nudging $teammate_name after $nudge_count tries" >> /tmp/teammate_idle_hook.log
    exit 0
fi

echo $((nudge_count + 1)) > "$nudge_file" 2>/dev/null || true

# exit 2: block this teammate's idle, feed the stderr straight to it, forcing /checkpoint first
threshold_min=$((CHECKPOINT_INTERVAL_SEC / 60))
if [ -n "$last_save" ]; then
    mins=$(( (now_epoch - last_save) / 60 ))   # time since the last checkpoint (not since spawn)
    since="You (${teammate_name}) last ran /checkpoint ~${mins} minutes ago (threshold ${threshold_min} min)."
else
    since="You (${teammate_name}) have no recorded /checkpoint since this spawn (threshold ${threshold_min} min)."
fi
[ "$hint_script" -eq 1 ] && since="${since} Next time, write it with the begin/finish steps of /checkpoint."
echo "[checkpoint reminder] ${since} Before going idle, run /checkpoint NOW to persist your current working state, so an unexpected session loss (SSH drop / crash) doesn't lose your latest work. This is required by Rule 13. Once the checkpoint completes you may idle normally and will not be reminded again. If you are a temporary subagent (not a resident teammate), or you have no file-write tool, IGNORE this reminder, idle normally, and report the situation to whoever spawned you. Do not retry." >&2
exit 2
