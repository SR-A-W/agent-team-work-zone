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

print_step "扫描工位 README 的守则区（跳过 docs/resources/meeting_room/archive/.upgrade）"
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
OLD_GITIGNORE_COMMENT="# $FROM_VER 升级追加：成员模型策略文件写入时的临时文件，以及 /remote-collab 的运行时文件（状态、摘要、查看任务、后台脚本的 pid；每次查看、合并、推送都会变）。"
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
    print_warn "_agent_team_work_zone/.gitignore 无法读取 —— 跳过 .gitignore 这一步，未做任何改动。"
    print_step "  请在能读取它之后自行删掉这几条旧规则（如果有）：${OLD_GITIGNORE_LINES[*]}"
    print_step "  以及这一行旧说明（如果有）：$OLD_GITIGNORE_COMMENT"
    print_step "  并加上这些规则：${NEW_GITIGNORE_LINES[*]}"
elif [ -f "$TARGET_DIR/.gitignore" ]; then
    print_step ".gitignore（删除 $FROM_VER 的三条摘要目录规则，以及 $FROM_VER 升级写在新增规则上方的那行说明：只删与之整行完全相同的行，其他行不动）"
    if remove_exact_lines "$TARGET_DIR/.gitignore" "${OLD_GITIGNORE_LINES[@]}" "$OLD_GITIGNORE_COMMENT"; then
        if [ "$REMOVE_EXACT_COUNT" -gt 0 ]; then
            print_success ".gitignore: 删除了 $REMOVE_EXACT_COUNT 行（行号是删除前的；要恢复哪一行，照原样加回去即可）："
            while IFS= read -r l; do print_step "  第 ${l%%: *} 行：${l#*: }"; done <<< "$REMOVE_EXACT_LINES"
            removed_rule=0
            while IFS= read -r l; do [ "${l#*: }" = "$OLD_GITIGNORE_COMMENT" ] || removed_rule=1; done <<< "$REMOVE_EXACT_LINES"
            [ "$removed_rule" -eq 0 ] || print_warn "你自己的 digests/ 目录以前被这些旧规则排除在 git 之外，现在会出现在 git status 里；要不要提交，由你决定。"
        else
            print_step "  .gitignore 里没有这些旧行，未删除任何行"
        fi
    fi
    print_step ".gitignore（只追加 $TO_VER 新增且缺少的规则）"
    if append_missing_lines "$TARGET_DIR/.gitignore" \
        "# $TO_VER 升级追加：/checkpoint 的草稿目录和临时文件；/remote-collab 查看成员的摘要目录，以及脚本写入被中断时留下的临时文件。" \
        "${NEW_GITIGNORE_LINES[@]}"; then
        [ "$APPEND_MISSING_COUNT" -gt 0 ] || print_step "  .gitignore 已含全部新规则，未改动"
    fi
else
    print_warn "这个安装里没有 _agent_team_work_zone/.gitignore —— 不新建（你可能在别处统一管理忽略规则）。"
    print_step "  如果工作区纳入 git 管理，请在你的忽略规则里删掉这几条旧规则（如果有）：${OLD_GITIGNORE_LINES[*]}"
    print_step "  并自行忽略这些运行时文件：${NEW_GITIGNORE_LINES[*]}"
fi

write_version "$TARGET_DIR/VERSION" "$TO_VER"

# --- What's new in this version ---
print_step "$TO_VER —— 新技能 /prepare-restart：重启、升级或关机前先让 lead 运行它；它让每个在线成员 checkpoint、逐个核对文件，全部确认后才告诉你可以重启。"
print_step "$TO_VER —— /checkpoint 改由脚本 atwz_checkpoint_write.sh 写文件结构。它只清理自己写的、带标记的快照，以前的快照一律不动。"
print_step "$TO_VER —— 空闲提醒的钩子已和这个脚本一起装好。成员文件还是旧格式（没有脚本记下的时间）时，钩子照旧按修改时间判断，升级不会因此多提醒。"
print_step "$TO_VER —— 摘要目录的忽略规则变了：只忽略查看成员（名字以 -remotewatch 结尾）的摘要目录和 remote_collab_digests/（见上面 .gitignore 的提示）。"
print_step "$TO_VER —— 工作守则加了\"只在项目根目录里写文件\"（精简守则第 11 条，完整守则第 7 条下）；第 13 条改为重启前先运行 /prepare-restart。所以守则块已刷新。"
print_step "守则块刷新时，上面提示过的旧块备份（<README>.teammate_rules.bak.<时间戳>、<README>.rules.bak.<时间戳>）留在对应 README 旁边，升级不会删除它们。确认里面没有你自己的笔记后，可以删掉。"
print_step "无需手动迁移。重启前先让 lead 运行 /prepare-restart（lead 的会话里如果还没有这个技能，就照旧让每个成员 /checkpoint），重启后对每个运行中的团队执行 /reactivate-team。"

print_success "$TO_VER applied"
