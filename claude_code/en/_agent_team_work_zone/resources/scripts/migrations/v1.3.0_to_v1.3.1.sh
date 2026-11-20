#!/usr/bin/env bash
#
# migrations/v1.3.0_to_v1.3.1.sh
#
# Migrates a _agent_team_work_zone/ from v1.3.0 to v1.3.1.
#   $1 UPGRADE_DIR  $2 TARGET_DIR   (invoked by upgrade.sh; do not run directly)
#
# PATCH: /checkpoint writes its structure with a script, a project-root boundary
# rule, a pre-restart check (/prepare-restart), and the second /remote-collab design.
#   - New scripts resources/scripts/atwz_checkpoint_write.sh and atwz_cron_expr.sh,
#     new skill resources/skills/prepare-restart/ (installed into .claude/skills/ by
#     bootstrap's install_skills like every other skill).
#   - Changed hook resources/hooks/teammate_idle_checkpoint.sh: hooks run in place from
#     resources/hooks/, so the resources/ overwrite below installs it, together with
#     atwz_checkpoint_write.sh; bootstrap then merges settings.json as usual.
#   - teammate_rules.md gains rule 11; README work rules 7 and 13 change.
#   - .gitignore: three digests patterns from v1.3.0 are removed (whole-line exact
#     matches only) and the new checkpoint / remote-collab patterns are appended.
# Behaviour: the usual framework-owned overwrite and block refreshes. The rules and
# teammate-rules texts changed, so each workstation README whose block differs gets a
# .bak of its old block. Nothing is created if .gitignore is absent.
# settings.conf, RULES_LEDGER.md and TEAMMATE_INFO.json are never created,
# changed or deleted. No schema change, no user-data migration.

set -euo pipefail
[ $# -ge 2 ] || { echo "Usage: $0 <UPGRADE_DIR> <TARGET_DIR>" >&2; exit 2; }
UPGRADE_DIR="$1"; TARGET_DIR="$2"
MIG_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=./common.sh
. "$MIG_DIR/common.sh"

FROM_VER="v1.3.0"
TO_VER="v1.3.1"

# remove_exact_lines <file> <line>... — delete every line of <file> that is exactly
# one of <line> (a trailing CR is ignored; any other difference, including spaces,
# keeps the line). Rewritten only when something matches. A regular file is replaced
# by an atomic mv of a temp copy that carries its mode (mktemp_beside); a symlink is
# written through (cat > link), so the link stays a link and its target keeps its mode.
# The caller checks that the file is readable first. Sets REMOVE_EXACT_COUNT and REMOVE_EXACT_LINES (one
# "<line number>: <text>" per removed line, so the caller can list them).
# Write error → warn, return 1.
remove_exact_lines() {
    local file="$1"; shift
    local want tmp
    REMOVE_EXACT_COUNT=0; REMOVE_EXACT_LINES=""
    want="$(printf '%s\n' "$@")"
    REMOVE_EXACT_LINES="$(ATWZ_WANT="$want" awk '
        BEGIN { n = split(ENVIRON["ATWZ_WANT"], w, "\n"); for (i = 1; i <= n; i++) if (w[i] != "") del[w[i]] = 1 }
        { l = $0; sub(/\r$/, "", l) } (l in del) { print NR ": " l }' "$file")"
    [ -n "$REMOVE_EXACT_LINES" ] || return 0
    REMOVE_EXACT_COUNT="$(printf '%s\n' "$REMOVE_EXACT_LINES" | wc -l | tr -d ' ')"
    if ! tmp="$(mktemp_beside "$file")"; then
        print_warn "Could not rewrite $file — left as is"; REMOVE_EXACT_COUNT=0; REMOVE_EXACT_LINES=""; return 1
    fi
    if ATWZ_WANT="$want" awk '
        BEGIN { n = split(ENVIRON["ATWZ_WANT"], w, "\n"); for (i = 1; i <= n; i++) if (w[i] != "") del[w[i]] = 1 }
        { l = $0; sub(/\r$/, "", l) } !(l in del)' "$file" > "$tmp"; then
        if [ -L "$file" ]; then
            cat "$tmp" > "$file" && rm -f "$tmp" && return 0
        else
            mv "$tmp" "$file" && return 0
        fi
    fi
    rm -f "$tmp"; print_warn "Could not rewrite $file — left as is"; REMOVE_EXACT_COUNT=0; REMOVE_EXACT_LINES=""; return 1
}

print_step "migration $FROM_VER → $TO_VER"
cp_framework_files "$UPGRADE_DIR" "$TARGET_DIR" "resources" "docs"
[ -f "$UPGRADE_DIR/CHANGELOG.md" ] && { cp "$UPGRADE_DIR/CHANGELOG.md" "$TARGET_DIR/CHANGELOG.md"; print_step "CHANGELOG.md"; }
# meeting_room/README.md is framework-owned (the rest of meeting_room/ is user data).
[ -f "$UPGRADE_DIR/meeting_room/README.md" ] && { mkdir -p "$TARGET_DIR/meeting_room"; cp "$UPGRADE_DIR/meeting_room/README.md" "$TARGET_DIR/meeting_room/README.md"; print_step "meeting_room/README.md"; }
[ -f "$UPGRADE_DIR/README.md" ] && { print_step "README.md (FRAMEWORK section)"; replace_framework_section "$UPGRADE_DIR/README.md" "$TARGET_DIR/README.md"; }
[ -f "$UPGRADE_DIR/README.md" ] && { print_step "README.md (RULES section)"; refresh_rules_section "$UPGRADE_DIR/README.md" "$TARGET_DIR/README.md"; }
[ -f "$UPGRADE_DIR/README.md" ] && { print_step "README.md (REFERENCE section)"; refresh_reference_section "$UPGRADE_DIR/README.md" "$TARGET_DIR/README.md"; }

print_step "Scanning workstation READMEs for the rules section (skipping docs/resources/meeting_room/archive/.upgrade)"
for d in "$TARGET_DIR"/*/; do
    d="${d%/}"
    base="$(basename "$d")"
    case "$base" in
        docs|resources|meeting_room|archive|.upgrade) continue ;;
    esac
    # Lead / flat workstation: full rules block — diff, back up, replace only if it differs.
    [ -f "$d/README.md" ] && refresh_rules_section "$UPGRADE_DIR/README.md" "$d/README.md"
    if [ -d "$d/teammates" ]; then
        for td in "$d/teammates"/*/; do
            [ -d "$td" ] || continue
            # Teammate workstation: TEAMMATE_RULES block, same diff + backup; no block → left alone.
            [ -f "${td}README.md" ] && refresh_teammate_rules_section "$UPGRADE_DIR/resources/teammate_rules.md" "${td}README.md"
        done
    fi
done

# .gitignore: remove the three v1.3.0 digests patterns and the comment line the v1.3.0
# migration wrote above its additions (it describes those patterns) — exact whole lines
# only — then append the patterns new in this version that the install lacks.
OLD_GITIGNORE_LINES=(
    '*_team/teammates/*/digests/'
    '*_team/digests/'
    '*/digests/'
)
# Written by the previous migration (to $FROM_VER) as the header of its additions; this
# language's exact text, with the version taken from FROM_VER. Must stay identical to
# the header line in the previous migration.
OLD_GITIGNORE_COMMENT="# Added by the $FROM_VER upgrade: the model policy's temp file, and /remote-collab runtime files (state, digests, loop job, watch pid; they change on every check, merge and push)."
NEW_GITIGNORE_LINES=(
    '*_team/teammates/*/.checkpoint_draft/'
    '*_team/teammates/*/.working-context.md.??????'
    '*_team/teammates/*-remotewatch/digests/'
    '*/remote_collab_digests/'
    '*/.remote_collab_state.tmp.*'
    '*_team/teammates/*-remotewatch/working-context.md.tmp.*'
    '*_team/teammates/*-remotewatch/loop_job.tmp.*'
    '*/.remote_collab_watch.pid.tmp.*'
)
if [ -f "$TARGET_DIR/.gitignore" ] && [ ! -r "$TARGET_DIR/.gitignore" ]; then
    print_warn "_agent_team_work_zone/.gitignore cannot be read — skipped the .gitignore step; nothing changed."
    print_step "  Once you can read it, remove these old patterns yourself (if present): ${OLD_GITIGNORE_LINES[*]}"
    print_step "  and this old comment line (if present): $OLD_GITIGNORE_COMMENT"
    print_step "  and add these patterns: ${NEW_GITIGNORE_LINES[*]}"
elif [ -f "$TARGET_DIR/.gitignore" ]; then
    print_step ".gitignore (remove the three $FROM_VER digests patterns and the comment line the $FROM_VER upgrade wrote above its additions: only lines that match one exactly; other lines are left alone)"
    if remove_exact_lines "$TARGET_DIR/.gitignore" "${OLD_GITIGNORE_LINES[@]}" "$OLD_GITIGNORE_COMMENT"; then
        if [ "$REMOVE_EXACT_COUNT" -gt 0 ]; then
            print_success ".gitignore: removed $REMOVE_EXACT_COUNT line(s) (line numbers are from before the removal; to keep one, add it back as shown):"
            while IFS= read -r l; do print_step "  line ${l%%: *}: ${l#*: }"; done <<< "$REMOVE_EXACT_LINES"
            removed_rule=0
            while IFS= read -r l; do [ "${l#*: }" = "$OLD_GITIGNORE_COMMENT" ] || removed_rule=1; done <<< "$REMOVE_EXACT_LINES"
            [ "$removed_rule" -eq 0 ] || print_warn "Any digests/ directory of your own was kept out of git by these old patterns and will now show up in git status; whether to commit it is up to you."
        else
            print_step "  .gitignore has none of these old lines; no line removed"
        fi
    fi
    print_step ".gitignore (append missing $TO_VER patterns only)"
    if append_missing_lines "$TARGET_DIR/.gitignore" \
        "# Added by the $TO_VER upgrade: the /checkpoint draft directory and temp file; the /remote-collab watcher's digests directory, and temp files left when a script write is interrupted." \
        "${NEW_GITIGNORE_LINES[@]}"; then
        [ "$APPEND_MISSING_COUNT" -gt 0 ] || print_step "  .gitignore already had all the new patterns; not changed"
    fi
else
    print_warn "No _agent_team_work_zone/.gitignore in this install — not created (you may manage ignores elsewhere)."
    print_step "  If you track the work zone in git, remove these old patterns from your ignore rules (if present): ${OLD_GITIGNORE_LINES[*]}"
    print_step "  and ignore these runtime files yourself: ${NEW_GITIGNORE_LINES[*]}"
fi

write_version "$TARGET_DIR/VERSION" "$TO_VER"

# --- What's new in this version ---
print_step "$TO_VER — new skill /prepare-restart: have the lead run it before a restart, an upgrade or a shutdown; it has every online teammate checkpoint, checks each file, and only when all are confirmed tells you it is safe to restart."
print_step "$TO_VER — /checkpoint now has the script atwz_checkpoint_write.sh write the file structure. It cleans up only the snapshots it wrote itself (they carry a marker); earlier snapshots are never touched."
print_step "$TO_VER — the idle-reminder hook was installed together with that script. While a teammate's file is still in the old format (no time recorded by the script), the hook judges by modification time as before, so the upgrade causes no extra reminders."
print_step "$TO_VER — the digests ignore patterns changed: only the watcher's digests directory (a teammate whose name ends in -remotewatch) and remote_collab_digests/ are ignored (see the .gitignore lines above)."
print_step "$TO_VER — the work rules gain \"write files only inside the project root\" (rule 11 of the condensed teammate rules, under rule 7 of the full rules); rule 13 now says to run /prepare-restart before a restart. So the rules blocks were refreshed."
print_step "The old-block backups reported above (<README>.teammate_rules.bak.<timestamp>, <README>.rules.bak.<timestamp>) stay next to their README; the upgrade does not delete them. Once you have confirmed they hold none of your own notes, you can delete them."
print_step "No manual migration needed. Before restarting, have the lead run /prepare-restart (if the lead's session does not have that skill yet, have each teammate run /checkpoint as before); after restarting, run /reactivate-team for each running team."

print_success "$TO_VER applied"
