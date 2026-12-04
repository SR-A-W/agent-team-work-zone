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
        print_warn "无法更新 $TARGET_DIR/$name —— 旧文件仍可用，但没有 home 目录检查；请以后从新模板里复制过来。"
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

# .gitattributes (new in this version: keeps .sh/.md/.json/.conf at LF line endings). Copied
# when the install has none; one that already matches is left as is; one of the user's own
# that differs is never overwritten — the template's lines are listed instead.
if [ -f "$UPGRADE_DIR/.gitattributes" ]; then
    if [ ! -e "$TARGET_DIR/.gitattributes" ]; then
        if cp "$UPGRADE_DIR/.gitattributes" "$TARGET_DIR/.gitattributes"; then
            print_step ".gitattributes（新增：.sh/.md/.json/.conf 文件在 git 里固定用 LF 行尾）"
        else
            print_warn "无法创建 $TARGET_DIR/.gitattributes —— 请以后从新模板里复制过来。"
        fi
    elif cmp -s "$UPGRADE_DIR/.gitattributes" "$TARGET_DIR/.gitattributes"; then
        print_step ".gitattributes 已是最新，未改动"
    else
        print_warn "_agent_team_work_zone/.gitattributes 是你自己的，和框架的不同 —— 未改动。框架的版本有下面这些规则，需要的请自行加上："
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
    print_warn "_agent_team_work_zone/.gitignore 无法读取 —— 跳过 .gitignore 这一步，未做任何改动。"
    print_step "  请在能读取它之后自行加上这些规则：${NEW_GITIGNORE_LINES[*]}"
elif [ -f "$TARGET_DIR/.gitignore" ]; then
    print_step ".gitignore（只追加 $TO_VER 新增且缺少的规则）"
    if append_missing_lines "$TARGET_DIR/.gitignore" \
        "# $TO_VER 升级追加：升级中断或部分失败时留下的 resources/、docs/ 临时副本（下次升级会删掉）。" \
        "${NEW_GITIGNORE_LINES[@]}"; then
        [ "$APPEND_MISSING_COUNT" -gt 0 ] || print_step "  .gitignore 已含全部新规则，未改动"
    fi
else
    print_warn "这个安装里没有 _agent_team_work_zone/.gitignore —— 不新建（你可能在别处统一管理忽略规则）。"
    print_step "  如果工作区纳入 git 管理，请自行忽略这些临时副本：${NEW_GITIGNORE_LINES[*]}"
fi

write_version "$TARGET_DIR/VERSION" "$TO_VER"

# --- What's new in this version ---
print_step "$TO_VER —— home 目录检查：项目目录就是你的 home 目录时，install.sh、upgrade.sh、bootstrap.sh 和 npm 命令会给出警告并停止；仍要在那里安装或升级，请加上 --allow-home（或设置环境变量 ATWZ_ALLOW_HOME=1）。新的 install.sh 和 upgrade.sh 已复制到这个安装里（见上）。"
print_step "$TO_VER —— 重启前检查：你说要重启、升级或关机时，lead 会先让每个在线成员 checkpoint、逐个核对文件，全部确认后才告诉你可以重启。这一步不需要你输入什么。"
print_step "$TO_VER —— working-context.md 超过 80 KB 时，下一次由脚本写 checkpoint 会把最旧的日志条目原样移到同目录的 working-context.archive.md；什么都不删。"
print_step "$TO_VER —— 升级时先把新的 resources/、docs/ 复制到旧的旁边，再换上去；中途失败时旧的仍在原处。.gitignore 忽略这些临时副本（见上）。"
print_step "$TO_VER —— 精简守则加了第 12 条（成员派代理帮忙时不传名字，免得多建出一个成员），第 2 条改了措辞；lead 守则改为由 lead 自己做重启前检查。所以守则块已刷新。"
print_step "守则块刷新时，上面提示过的旧块备份（<README>.teammate_rules.bak.<时间戳>、<README>.rules.bak.<时间戳>）留在对应 README 旁边，升级不会删除它们。确认里面没有你自己的笔记后，可以删掉。"
print_step "无需手动迁移。重启之前先告诉 lead 你要重启，等它说可以了再重启；重启后对每个运行中的团队执行 /reactivate-team。"

print_success "$TO_VER applied"
