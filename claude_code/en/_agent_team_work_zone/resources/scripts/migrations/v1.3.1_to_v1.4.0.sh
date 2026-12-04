#!/usr/bin/env bash
#
# migrations/v1.3.1_to_v1.4.0.sh
#
# Migrates a _agent_team_work_zone/ from v1.3.1 to v1.4.0.
#   $1 UPGRADE_DIR  $2 TARGET_DIR   (invoked by upgrade.sh; do not run directly)
#
# MINOR: home-folder check with --allow-home, the lead runs the pre-restart check by
# itself, three kinds of agent told apart, large working-context.md files archived,
# upgrade copies swapped in instead of deleted first, shared scripts hardened.
#   - resources/ and docs/: the usual overwrite (new script resources/scripts/atwz_platform.sh;
#     changed hooks run in place from resources/hooks/; skills reinstalled by bootstrap).
#   - Zone-root install.sh and upgrade.sh are copied, so the home-folder check and
#     --allow-home reach existing installs (no earlier migration copied install.sh, and
#     the last one that copied upgrade.sh came before the home-folder check).
#   - teammate_rules.md gains item 12 and rewords item 2; README lead rules change.
#   - New .gitattributes at the zone root: copied when the install has none.
#   - .gitignore: the four patterns for upgrade temp copies are appended.
# Behaviour: the usual framework-owned overwrite and block refreshes. The rules and
# teammate-rules texts changed, so each workstation README whose block differs gets a
# .bak of its old block. Nothing is created if .gitignore is absent. A .gitattributes of
# the user's own is never overwritten. settings.conf, RULES_LEDGER.md and
# TEAMMATE_INFO.json are never created, changed or deleted. No schema change, no
# user-data migration.

set -euo pipefail
[ $# -ge 2 ] || { echo "Usage: $0 <UPGRADE_DIR> <TARGET_DIR>" >&2; exit 2; }
UPGRADE_DIR="$1"; TARGET_DIR="$2"
MIG_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=./common.sh
. "$MIG_DIR/common.sh"

FROM_VER="v1.3.1"
TO_VER="v1.4.0"

# copy_entry_script <name> — copy the zone-root <name> (install.sh / upgrade.sh) from the
# new template. The old upgrade.sh may be the very script running this upgrade and bash
# reads scripts as it runs, so never rewrite in place: write a temp file beside it (keeping
# its mode) and rename it over the old one; the running copy keeps its old inode.
copy_entry_script() {
    local name="$1" t=""
    [ -f "$UPGRADE_DIR/$name" ] || return 0
    if t="$(mktemp_beside "$TARGET_DIR/$name")" && cat "$UPGRADE_DIR/$name" > "$t" && mv "$t" "$TARGET_DIR/$name"; then
        print_step "$name"
    else
        [ -n "$t" ] && rm -f "$t"
        print_warn "Could not update $TARGET_DIR/$name — the old one still works but has no home-folder check; copy it from the new template later."
    fi
}

print_step "migration $FROM_VER → $TO_VER"
cp_framework_files "$UPGRADE_DIR" "$TARGET_DIR" "resources" "docs"
[ -f "$UPGRADE_DIR/CHANGELOG.md" ] && { cp "$UPGRADE_DIR/CHANGELOG.md" "$TARGET_DIR/CHANGELOG.md"; print_step "CHANGELOG.md"; }
# meeting_room/README.md is framework-owned (the rest of meeting_room/ is user data).
[ -f "$UPGRADE_DIR/meeting_room/README.md" ] && { mkdir -p "$TARGET_DIR/meeting_room"; cp "$UPGRADE_DIR/meeting_room/README.md" "$TARGET_DIR/meeting_room/README.md"; print_step "meeting_room/README.md"; }
# Zone-root entry scripts (framework-owned).
copy_entry_script upgrade.sh
copy_entry_script install.sh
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

# .gitattributes (new in this version: keeps .sh/.md/.json/.conf at LF line endings). Copied
# when the install has none; one that already matches is left as is; one of the user's own
# that differs is never overwritten — the template's lines are listed instead.
if [ -f "$UPGRADE_DIR/.gitattributes" ]; then
    if [ ! -e "$TARGET_DIR/.gitattributes" ]; then
        if cp "$UPGRADE_DIR/.gitattributes" "$TARGET_DIR/.gitattributes"; then
            print_step ".gitattributes (new: .sh/.md/.json/.conf files keep LF line endings in git)"
        else
            print_warn "Could not create $TARGET_DIR/.gitattributes — copy it from the new template later."
        fi
    elif cmp -s "$UPGRADE_DIR/.gitattributes" "$TARGET_DIR/.gitattributes"; then
        print_step ".gitattributes already up to date; not changed"
    else
        print_warn "_agent_team_work_zone/.gitattributes is your own and differs from the framework's — not changed. The framework's version has these rules; add any you want:"
        while IFS= read -r l; do
            case "$l" in ''|'#'*) ;; *) print_step "  $l" ;; esac
        done < "$UPGRADE_DIR/.gitattributes"
    fi
fi

# .gitignore: append the patterns new in this version that the install lacks.
NEW_GITIGNORE_LINES=(
    '/.resources.old.*/'
    '/.resources.new.*/'
    '/.docs.old.*/'
    '/.docs.new.*/'
)
if [ -f "$TARGET_DIR/.gitignore" ] && [ ! -r "$TARGET_DIR/.gitignore" ]; then
    print_warn "_agent_team_work_zone/.gitignore cannot be read — skipped the .gitignore step; nothing changed."
    print_step "  Once you can read it, add these patterns: ${NEW_GITIGNORE_LINES[*]}"
elif [ -f "$TARGET_DIR/.gitignore" ]; then
    print_step ".gitignore (append missing $TO_VER patterns only)"
    if append_missing_lines "$TARGET_DIR/.gitignore" \
        "# Added by the $TO_VER upgrade: temp copies of resources/ and docs/ left by an interrupted or partly failed upgrade (the next upgrade removes them)." \
        "${NEW_GITIGNORE_LINES[@]}"; then
        [ "$APPEND_MISSING_COUNT" -gt 0 ] || print_step "  .gitignore already had all the new patterns; not changed"
    fi
else
    print_warn "No _agent_team_work_zone/.gitignore in this install — not created (you may manage ignores elsewhere)."
    print_step "  If you track the work zone in git, ignore these temp copies yourself: ${NEW_GITIGNORE_LINES[*]}"
fi

write_version "$TARGET_DIR/VERSION" "$TO_VER"

# --- What's new in this version ---
print_step "$TO_VER — home-folder check: install.sh, upgrade.sh, bootstrap.sh and the npm commands now stop with a warning when the project folder is your home folder; add --allow-home (or set ATWZ_ALLOW_HOME=1) to go ahead there anyway. The new install.sh and upgrade.sh were copied into this install (see above)."
print_step "$TO_VER — pre-restart check: when you say you are about to restart, upgrade or shut down, the lead first has every online teammate checkpoint, checks each file, and only when all are confirmed tells you it is safe to restart. You do not need to type anything for it."
print_step "$TO_VER — a working-context.md over 80 KB gets its oldest journal entries moved, word for word, to working-context.archive.md in the same folder at the next script-written checkpoint; nothing is deleted."
print_step "$TO_VER — upgrades now copy the new resources/ and docs/ beside the old ones and swap them in, so a failure partway leaves the old copy in place; .gitignore ignores the temp copies (see above)."
print_step "$TO_VER — the teammate rules gain item 12 (when a teammate sends an agent to help, it leaves out the name, so no extra teammate is created) and item 2 is reworded; the lead's rules now say the lead runs the pre-restart check by itself. So the rules blocks were refreshed."
print_step "The old-block backups reported above (<README>.teammate_rules.bak.<timestamp>, <README>.rules.bak.<timestamp>) stay next to their README; the upgrade does not delete them. Once you have confirmed they hold none of your own notes, you can delete them."
print_step "No manual migration needed. Before restarting, tell the lead you are about to restart and wait until it says you can; after restarting, run /reactivate-team for each running team."

print_success "$TO_VER applied"
