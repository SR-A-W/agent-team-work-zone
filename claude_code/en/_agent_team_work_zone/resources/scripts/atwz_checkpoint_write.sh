#!/usr/bin/env bash
#
# atwz_checkpoint_write.sh — gives a teammate's working-context.md a fixed structure.
#
# Usage:
#   atwz_checkpoint_write.sh begin  <ws> --trigger <task_completed|idle|manual|lead_request> [--no-journal] [--lang zh|en]
#   atwz_checkpoint_write.sh finish <ws>
#   atwz_checkpoint_write.sh verify <ws>
#
#   <ws> = ABSOLUTE workstation directory …/_agent_team_work_zone/<team>/teammates/<name>
#
# begin   creates <ws>/.checkpoint_draft/ with two small drafts: part_a.md (the nine Part A
#         headings, each followed by a placeholder) and, unless --no-journal, journal_entry.md
#         (the subject and the four journal items). The model replaces every placeholder.
# finish  checks the drafts. If anything is missing it prints "failed: <what>", exits 1 and
#         leaves working-context.md and the drafts untouched. Otherwise it assembles a new
#         working-context.md (timestamp and structure written here), replaces the old file
#         atomically, removes the drafts and runs atwz_checkpoint_git.sh save. While doing so it
#         keeps the old Part A as one indented "auto-preserved" entry at the end of Part B
#         (earlier snapshots written by this script, and only those, are dropped), demotes the
#         previous entry's verbatim turns to the one-line summary written in the journal draft,
#         and adds the new entry (at the end, or right below the marker line of a newest-first file).
#         When the new file is over 80 KB it moves the oldest Part B entries, whole, to the end of
#         <ws>/working-context.archive.md until the file is at most 40 KB (the 3 newest journal
#         entries and the newest auto-preserved snapshot always stay), and keeps one pointer line
#         below the Part B heading.
# verify  read-only. Prints one line: "ok last=<_Last updated>" (plus " written_by_hand" when
#         the file has no line written by this script), "incomplete: <what is missing>", or
#         "missing". Exit 0 for ok, 1 otherwise.
#
# This file is byte-identical in the zh and en templates. The fixed text it writes (Part A/B
# heading lines, journal item names, placeholders) is chosen by --lang at begin and stored
# with the drafts; without --lang it follows the existing file's Part A heading, else en.
# Reading (finish, verify, the idle hook) recognises both languages.
#
# KEEP IN SYNC: the nine Part A headings and the Part A/B heading lines also appear in
# resources/skills/checkpoint/SKILL.md (and are read by resources/skills/reactivate-team).
# Change one, change the other.
#
# Portable: bash 3.2 (macOS) and Linux; POSIX awk and sed only (no gawk extensions).

set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P)
SELF="$SCRIPT_DIR/atwz_checkpoint_write.sh"

# Windows path forms (C:\a\b, C:/a/b → /c/a/b): atwz_platform.sh, if present. The fallback is defined first,
# so loading the file replaces it and a copy without the file still works.
atwz_path() { printf '%s\n' "$1"; }
[ -f "$SCRIPT_DIR/atwz_platform.sh" ] && . "$SCRIPT_DIR/atwz_platform.sh"

usage() {
    echo "usage: atwz_checkpoint_write.sh begin <ws> --trigger <task_completed|idle|manual|lead_request> [--no-journal] [--lang zh|en] | finish <ws> | verify <ws>" >&2
    exit 2
}

# The nine Part A headings, "|"-separated (awk -v cannot carry newlines on every awk).
SECTIONS='### 1. Current Objective|### 2. Active Task|### 3. Completed Since Last Checkpoint|### 4. In-Flight Work|### 5. Decisions and Rationale|### 6. Open Questions and Blockers|### 7. Commitments to Others|### 8. Critical File References|### 9. Cross-Session Notes'

# Placeholders, both languages (finish recognises either)
PH_ZH='（待填）'
PH_EN='(to fill)'

# Titles of auto-preserved Part A entries, in both languages (plus the older en wording).
KEEP_ZH='[自动保留：覆写前的 Part A 快照]'
KEEP_EN='[auto-preserved: Part A snapshot before overwrite]'
KEEP_OLD_EN='[auto-preserved prior Part A snapshot before overwrite]'

# Marker line written right below the heading of each snapshot this script keeps; only snapshots
# with it are ever removed again.
SNAP_MARK='<!-- auto-preserved by atwz_checkpoint_write.sh -->'

# A line containing one of these marks a newest-first journal (new entries go right below it).
NEWEST_ZH='新条目请加在本注释正下方'
NEWEST_EN='add new entries directly below this comment'

# Start of the "last turns verbatim" item, in both languages.
VERB_ZH='- **最近 3-4 轮对话（逐字原文）**'
VERB_ZH2='- **最近 3–4 轮对话（逐字原文）**'
VERB_EN='- **Last 3-4 turns (verbatim)**'
VERB_EN2='- **Last 3–4 turns (verbatim)**'

set_lang() { # set_lang zh|en
    if [ "$1" = zh ]; then
        PART_A='## Part A — Current-State Snapshot（覆写式，每次重生，可纠错）'
        PART_B='## Part B — Work Journal（追加式，append-only，形成 work history）'
        PART_B_NOTE='<!-- 每次 checkpoint 在本段末尾 append 一条；历史条目除"逐字降级"外不删改。 -->'
        PH='（待填）'
        PH_PREV='（待填；没有上一条就写"无"）'
        J_SUBJ='主题：'
        J_F1='- **发生了什么**：'
        J_F2='- **近期对话纪要**：'
        J_F3='- **关键往来原文**：'
        J_F4='- **最近 3-4 轮对话（逐字原文）**：'
        J_PREV='上一条日志逐字原文的纪要：'
        DEMOTED='- **最近 3-4 轮对话（已降级为纪要）**：'
        KEEP="$KEEP_ZH"
    else
        PART_A='## Part A — Current-State Snapshot (overwritten, regenerated each time, correctable)'
        PART_B='## Part B — Work Journal (append-only, forms a work history)'
        PART_B_NOTE='<!-- Each checkpoint appends one entry at the end; historical entries are not deleted/edited except "verbatim demotion". -->'
        PH='(to fill)'
        PH_PREV='(to fill; write "None" if there is no previous entry)'
        J_SUBJ='Subject: '
        J_F1='- **What happened**: '
        J_F2='- **Recent conversation summary**: '
        J_F3='- **Verbatim key exchanges**: '
        J_F4='- **Last 3-4 turns (verbatim)**: '
        J_PREV='Summary of the previous entry'"'"'s verbatim turns: '
        DEMOTED='- **Last 3-4 turns (demoted to summary)**: '
        KEEP="$KEEP_EN"
    fi
}

check_ws() { # check_ws <ws> → sets WS WC DRAFT
    WS=$(atwz_path "$1"); WS="${WS%/}"
    case "$WS" in /*) ;; *) echo "error: <ws> must be an absolute path: $1" >&2; exit 2 ;; esac
    [ -d "$WS" ] || { echo "error: not a directory: $WS" >&2; exit 2; }
    [ "$(basename "$(dirname "$WS")")" = teammates ] || { echo "error: not a teammate workstation (…/teammates/<name>): $WS" >&2; exit 2; }
    WC="$WS/working-context.md"
    DRAFT="$WS/.checkpoint_draft"
}

file_mode_for_new() { # octal mode a new file would get under the current umask
    printf '%o' $(( 0666 & ~0$(umask) ))
}

# ---------------------------------------------------------------- begin
cmd_begin() {
    [ $# -ge 1 ] || usage
    check_ws "$1"; shift
    local trigger="" journal=yes lang=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --trigger) [ $# -ge 2 ] || usage; trigger="$2"; shift 2 ;;
            --no-journal) journal=no; shift ;;
            --lang) [ $# -ge 2 ] || usage; lang="$2"; shift 2 ;;
            *) usage ;;
        esac
    done
    case "$trigger" in task_completed|idle|manual|lead_request) ;; *) usage ;; esac
    case "$lang" in
        zh|en) ;;
        "") if [ -f "$WC" ] && grep -q '^## Part A — Current-State Snapshot（' "$WC" 2>/dev/null; then lang=zh; else lang=en; fi ;;
        *) usage ;;
    esac
    set_lang "$lang"

    if [ -d "$DRAFT" ]; then
        rm -rf "$DRAFT"
        echo "note: an unfinished draft was replaced"
    fi
    mkdir -p "$DRAFT" || { echo "error: cannot create $DRAFT" >&2; exit 1; }

    local old_ifs="$IFS" s
    IFS='|'
    for s in $SECTIONS; do
        printf '%s\n%s\n\n' "$s" "$PH"
    done > "$DRAFT/part_a.md"
    IFS="$old_ifs"

    if [ "$journal" = yes ]; then
        printf '%s\n%s\n%s\n%s\n%s\n%s\n' \
            "$J_SUBJ$PH" "$J_F1$PH" "$J_F2$PH" "$J_F3$PH" "$J_F4$PH" "$J_PREV$PH_PREV" \
            > "$DRAFT/journal_entry.md"
    fi
    printf 'trigger=%s\njournal=%s\nlang=%s\n' "$trigger" "$journal" "$lang" > "$DRAFT/meta"

    echo "draft: $DRAFT/part_a.md"
    [ "$journal" = yes ] && echo "draft: $DRAFT/journal_entry.md"
    echo "Replace every \"$PH\" in the draft(s) above (write \"None\"/\"无\" where there is nothing), then run:"
    echo "  bash $SELF finish $WS"
}

# ---------------------------------------------------------------- finish helpers
check_part_a() { # check_part_a <file>; prints one "failed: …" line per problem and returns 1 if any
    awk -v secs="$SECTIONS" -v ph1="$PH_ZH" -v ph2="$PH_EN" '
    function nm(s) { sub(/^### /, "", s); return s }
    function bad(m) { print "failed: " m; nb++ }
    BEGIN { n = split(secs, S, "|"); cur = 0; last = 0; order = 0; partline = 0; nb = 0 }
    {
        t = $0; sub(/\r$/, "", t); sub(/[ \t]+$/, "", t)
        if (t ~ /^## Part /) partline = 1
        hit = 0
        for (i = 1; i <= n; i++) if (t == S[i]) hit = i
        if (hit) { cnt[hit]++; if (hit <= last) order = 1; last = hit; cur = hit; next }
        if (index(t, "（待填") || index(t, "(to fill")) ph[cur] = 1
        if (cur && t ~ /[^ \t]/) body[cur] = 1
    }
    END {
        for (i = 1; i <= n; i++) {
            if (!cnt[i]) bad("section " nm(S[i]) " is missing")
            else if (cnt[i] > 1) bad("section " nm(S[i]) " appears more than once")
            else if (ph[i]) bad("section " nm(S[i]) " still says " ph1 " / " ph2)
            else if (!body[i]) bad("section " nm(S[i]) " is empty (write None / 无 if there is nothing)")
        }
        if (ph[0]) bad("part_a.md has a placeholder before the first heading")
        if (order) bad("the nine sections in part_a.md are out of order")
        if (partline) bad("remove the \"## Part …\" line from part_a.md; finish writes the Part A/B headings itself")
        if (nb) exit 1
    }' "$1"
}

# split_journal <draft> <subject_out> <body_out> <summary_out>
# Checks the journal draft and, when it is complete, writes its three pieces; otherwise prints one
# "failed: …" line per problem and returns 1. Labels are matched with their trailing spaces
# removed, so "Subject:x" and "Subject: x" both count.
split_journal() {
    awk -v l1="$J_SUBJ" -v l2="$J_F1" -v l3="$J_F2" -v l4="$J_F3" -v l5="$J_F4" -v l6="$J_PREV" \
        -v ph1="$PH_ZH" -v ph2="$PH_EN" -v so="$2" -v bo="$3" -v po="$4" '
    function rtrim(s) { sub(/[ \t]+$/, "", s); return s }
    function ltrim(s) { sub(/^[ \t]+/, "", s); return s }
    function nm(s) { sub(/^- \*\*/, "", s); sub(/\*\*(：|:)$/, "", s); sub(/(：|:)$/, "", s); return s }
    function bad(m) { print "failed: " m; nb++ }
    BEGIN {
        L[1] = rtrim(l1); L[2] = rtrim(l2); L[3] = rtrim(l3); L[4] = rtrim(l4); L[5] = rtrim(l5); L[6] = rtrim(l6)
        cur = 0; last = 0; order = 0; nl = 0; nb = 0
    }
    {
        line = $0; sub(/\r$/, "", line)
        hit = 0
        for (i = 1; i <= 6; i++) if (index(line, L[i]) == 1) { hit = i; break }
        if (hit) {
            seen[hit]++; if (hit <= last) order = 1; last = hit; cur = hit
            rest = substr(line, length(L[hit]) + 1)
            if (rest ~ /[^ \t]/) has[hit] = 1
            first[hit] = ltrim(rest)
        } else if (cur && line ~ /[^ \t]/) has[cur] = 1
        if (index(line, "（待填") || index(line, "(to fill")) ph[cur] = 1
        nl++; LN[nl] = line; F[nl] = cur
    }
    END {
        for (i = 1; i <= 6; i++) {
            if (!seen[i]) bad("journal item " nm(L[i]) " is missing")
            else if (seen[i] > 1) bad("journal item " nm(L[i]) " appears more than once")
            else if (ph[i]) bad("journal item " nm(L[i]) " still says " ph1 " / " ph2)
            else if (!has[i]) bad("journal item " nm(L[i]) " is empty")
        }
        if (ph[0]) bad("journal_entry.md has a placeholder before the first item")
        if (order) bad("the items in journal_entry.md are out of order")
        if (nb) exit 1
        # subject: first line only
        print rtrim(first[1]) > so
        # body: items 2–5 as written; drop trailing blank lines
        e = 0
        for (k = 1; k <= nl; k++) if (F[k] >= 2 && F[k] <= 5 && LN[k] ~ /[^ \t]/) e = k
        for (k = 1; k <= e; k++) if (F[k] >= 2 && F[k] <= 5) print LN[k] > bo
        # summary of the previous verbatim turns: rest of its line plus continuation lines
        e = 0
        for (k = 1; k <= nl; k++) if (F[k] == 6 && LN[k] ~ /[^ \t]/) e = k
        started = 0
        for (k = 1; k <= e; k++) if (F[k] == 6) {
            if (!started) { print rtrim(first[6]) > po; started = 1 } else print LN[k] > po
        }
    }' "$1"
}

# split_old <old wc> <part_a_out> <part_b_out>  → part_b_out is created only when the old file has a Part B
split_old() {
    awk -v ao="$2" -v bo="$3" '
    { n++; L[n] = $0; t = $0; sub(/\r$/, "", t)
      if (!a && !b && t ~ /^## Part A/) a = n
      if (!b && t ~ /^## Part B/) b = n }
    END {
        if (b) for (k = b; k <= n; k++) print L[k] > bo
        if (a) { s = a + 1 } else {
            s = 1
            while (s <= n) {
                t = L[s]; sub(/\r$/, "", t)
                if (t ~ /^# Working Context/ || t ~ /^_Last updated:/ || t ~ /^<!-- checkpoint written by / || t !~ /[^ \t]/) s++
                else break
            }
        }
        e = (b ? b - 1 : n)
        while (e >= s && L[e] !~ /[^ \t\r]/) e--
        while (s <= e && L[s] !~ /[^ \t\r]/) s++
        for (k = s; k <= e; k++) print L[k] > ao
    }' "$1"
}

# build_part_b <part_b> <summary file|""> <snapshot file|""> <entry file|""> <out>
# Entry boundaries are only dated entry headings ("### YYYY-MM-DD…"); any other "###" line (for
# example the section headings inside an old unindented snapshot) belongs to the entry above it.
# - snapshot given: drop the earlier snapshots this script wrote (heading with the auto-preserved
#   title AND the marker line right below it); hand-written or old-style ones are never touched;
#   then add the new snapshot at the end.
# - Order: a line containing NEWEST_ZH / NEWEST_EN marks a newest-first file: the previous entry
#   is the first dated entry below that line, and the new entry goes right below it. Otherwise
#   the previous entry is the last one, and the new entry goes at the end.
# - summary given: demote the previous entry's verbatim turns to "<DEMOTED><summary>", but only
#   when its timestamp is the newest of all entries; otherwise print a note and change nothing.
build_part_b() {
    awk -v k1="$KEEP_ZH" -v k2="$KEEP_EN" -v k3="$KEEP_OLD_EN" -v mark="$SNAP_MARK" \
        -v nz="$NEWEST_ZH" -v ne="$NEWEST_EN" \
        -v v1="$VERB_ZH" -v v2="$VERB_ZH2" -v v3="$VERB_EN" -v v4="$VERB_EN2" -v dem="$DEMOTED" \
        -v sumf="$2" -v snapf="$3" -v entf="$4" -v out="$5" '
    function trim(s) { sub(/\r$/, "", s); sub(/[ \t]+$/, "", s); return s }
    function ts(s,   a) { a = s; sub(/^### /, "", a); sub(/[ \t].*$/, "", a); return a }
    function endof(k,   j) { for (j = k + 1; j <= n; j++) if (T[j]) return j - 1; return n }
    { n++; L[n] = $0 }
    END {
        mk = 0
        for (k = 1; k <= n; k++) {
            t = trim(L[k]); T[k] = 0; D[k] = 0
            if (!mk && (index(t, nz) || index(t, ne))) mk = k
            if (t ~ /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) {
                if (index(t, k1) || index(t, k2) || index(t, k3)) T[k] = 1; else T[k] = 3
            }
        }
        for (k = 1; k < n; k++) if (T[k] == 1 && trim(L[k + 1]) == mark) T[k] = 2
        if (snapf != "") for (k = 1; k <= n; k++) if (T[k] == 2) { e = endof(k); for (j = k; j <= e; j++) D[j] = 1 }
        # the previous entry
        tg = 0
        if (mk) { for (k = mk + 1; k <= n; k++) if (T[k] == 3) { tg = k; break } }
        else for (k = 1; k <= n; k++) if (T[k] == 3) tg = k
        ds = 0; de = 0
        if (sumf != "") {
            if (!tg) print "note: previous verbatim tail not found; left as is"
            else {
                newest = ""
                for (k = 1; k <= n; k++) if (T[k] == 3 && ts(L[k]) > newest) newest = ts(L[k])
                if (ts(L[tg]) < newest) print "note: previous entry is not the newest; not demoted (" ts(L[tg]) " < " newest ")"
                else {
                    e = endof(tg)
                    for (k = tg + 1; k <= e; k++)
                        if (index(L[k], v1) == 1 || index(L[k], v2) == 1 || index(L[k], v3) == 1 || index(L[k], v4) == 1) { ds = k; de = e; break }
                    if (!ds) print "note: previous verbatim tail not found; left as is"
                }
            }
        }
        m = 0
        for (k = 1; k <= n; k++) {
            if (D[k]) continue
            if (ds && k == ds) {
                first = 1
                while ((getline s < sumf) > 0) { if (first) { O[++m] = dem s; first = 0 } else O[++m] = s }
                close(sumf)
                if (first) O[++m] = dem
                if (de < n) O[++m] = ""
                k = de; continue
            }
            O[++m] = L[k]
            if (mk && k == mk && entf != "") {
                O[++m] = ""
                while ((getline s < entf) > 0) O[++m] = s
                close(entf)
            }
        }
        while (m > 0 && O[m] !~ /[^ \t\r]/) m--
        if (snapf != "") { O[++m] = ""; while ((getline s < snapf) > 0) O[++m] = s; close(snapf) }
        if (entf != "" && !mk) { O[++m] = ""; while ((getline s < entf) > 0) O[++m] = s; close(entf) }
        for (k = 1; k <= m; k++) print O[k] > out
        if (m == 0) printf "" > out
    }' "$1"
}

# ---------------------------------------------------------------- rotation
# rotate_part_b <assembled> <archive> <out> <iso> <lang>
# If <assembled> is over ROT_HIGH bytes: move the oldest Part B entries (oldest by the timestamp in
# the heading, not by position) to the end of <archive> until the rest is at most ROT_LOW bytes.
# The ROT_KEEP newest journal entries and the newest auto-preserved snapshot are never moved, even
# if the rest stays over ROT_LOW. <archive> is only appended to. The pointer line below the Part B
# heading is replaced. Writes the result to <out> and prints the number of entries moved; prints 0
# (and writes nothing) when nothing was moved or the archive could not be written.
ROT_HIGH=81920; ROT_LOW=40960; ROT_KEEP=3
rotate_part_b() {
    local size work res cnt first last total earliest ptr
    size=$(wc -c < "$1" | tr -d ' ')
    [ "$size" -gt "$ROT_HIGH" ] || { echo 0; return 0; }
    work=$(dirname "$3")
    res=$(LC_ALL=C awk -v k1="$KEEP_ZH" -v k2="$KEEP_EN" -v k3="$KEEP_OLD_EN" -v keep="$ROT_KEEP" \
        -v low="$ROT_LOW" -v size="$size" -v mo="$work/rot_moved" -v ko="$work/rot_kept" '
    function trim(s) { sub(/\r$/, "", s); sub(/[ \t]+$/, "", s); return s }
    function ts(s,   a) { a = s; sub(/^### /, "", a); sub(/[ \t].*$/, "", a); return a }
    { n++; L[n] = $0 }
    END {
        b = 0; for (k = 1; k <= n; k++) if (trim(L[k]) ~ /^## Part B/) { b = k; break }
        ne = 0
        if (b) for (k = b + 1; k <= n; k++) {
            t = trim(L[k])
            if (t ~ /^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) {
                ne++; S[ne] = k; TS[ne] = ts(t); SN[ne] = (index(t, k1) || index(t, k2) || index(t, k3)) ? 1 : 0
            }
        }
        for (i = 1; i <= ne; i++) {
            E[i] = (i < ne ? S[i + 1] - 1 : n); BY[i] = 0
            for (k = S[i]; k <= E[i]; k++) BY[i] += length(L[k]) + 1
        }
        # protect the newest snapshot and the keep newest journal entries
        p = 0; for (i = 1; i <= ne; i++) if (SN[i] && (!p || TS[i] >= TS[p])) p = i
        if (p) P[p] = 1
        for (r = 1; r <= keep; r++) {
            p = 0; for (i = 1; i <= ne; i++) if (!SN[i] && !P[i] && (!p || TS[i] >= TS[p])) p = i
            if (p) P[p] = 1
        }
        cur = size + 120; cnt = 0; first = ""; last = ""
        while (cur > low) {
            p = 0; for (i = 1; i <= ne; i++) if (!P[i] && !M[i] && (!p || TS[i] < TS[p])) p = i
            if (!p) break
            M[p] = 1; cur -= BY[p]; cnt++
            if (first == "" || TS[p] < first) first = TS[p]
            if (last == "" || TS[p] > last) last = TS[p]
        }
        if (!cnt) { print 0; exit }
        for (i = 1; i <= ne; i++) if (M[i]) for (k = S[i]; k <= E[i]; k++) X[k] = 1
        for (k = 1; k <= n; k++) if (X[k]) print L[k] > mo; else print L[k] > ko
        print cnt " " first " " last
    }' "$1") || { echo 0; return 0; }
    cnt=${res%% *}
    [ "${cnt:-0}" -gt 0 ] 2>/dev/null || { echo 0; return 0; }
    first=$(echo "$res" | cut -d' ' -f2); last=$(echo "$res" | cut -d' ' -f3)
    {
        [ -s "$2" ] && printf '\n'
        printf '<!-- moved by atwz_checkpoint_write.sh at %s: %s entries, %s … %s -->\n' "$4" "$cnt" "$first" "$last"
        cat "$work/rot_moved"
    } >> "$2" || { echo 0; return 0; }
    total=$(LC_ALL=C awk '/^### [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { c++; t = $2; if (e == "" || t < e) e = t } END { print c + 0 " " e }' "$2")
    earliest=${total#* }; total=${total%% *}
    if [ "$5" = zh ]; then
        ptr="<!-- 较早的条目在 working-context.archive.md（共 $total 条，最早 $earliest） -->"
    else
        ptr="<!-- Earlier entries are in working-context.archive.md ($total in all, earliest $earliest) -->"
    fi
    # pointer: drop the old one, then put it below the Part B note (above it when the note is the
    # newest-first marker, so that new entries never land above the pointer)
    LC_ALL=C awk -v ptr="$ptr" -v nz="$NEWEST_ZH" -v ne="$NEWEST_EN" '
    { t = $0; sub(/\r$/, "", t) }
    !b && t ~ /^## Part B/ { print; b = 1; st = 1; next }
    st == 1 {
        if (t ~ /^<!--/ && index(t, "working-context.archive.md")) next
        if (t ~ /^<!--/ && !index(t, nz) && !index(t, ne)) { print; print ptr; st = 2; next }
        print ptr; st = 2
    }
    st == 2 && t ~ /^<!--/ && index(t, "working-context.archive.md") { next }
    t ~ /^### [0-9]/ { st = 3 }
    { print }
    END { if (st == 1) print ptr }' "$work/rot_kept" > "$3" || { echo 0; return 0; }
    echo "$cnt"
}

# ---------------------------------------------------------------- finish
cmd_finish() {
    [ $# -eq 1 ] || usage
    check_ws "$1"
    [ -f "$DRAFT/meta" ] && [ -f "$DRAFT/part_a.md" ] || { echo "failed: no draft in $DRAFT; run begin first"; exit 1; }
    local trigger journal lang
    trigger=$(sed -n 's/^trigger=//p' "$DRAFT/meta")
    journal=$(sed -n 's/^journal=//p' "$DRAFT/meta")
    lang=$(sed -n 's/^lang=//p' "$DRAFT/meta")
    set_lang "$lang"

    local work="$DRAFT/.work"
    rm -rf "$work"; mkdir -p "$work" || { echo "failed: cannot create $work"; exit 1; }

    # Check both drafts and report every problem at once; the drafts stay as they are, so the
    # teammate fixes them and runs finish again (begin again would empty them).
    local bad=0
    check_part_a "$DRAFT/part_a.md" || bad=1
    if [ "$journal" = yes ]; then
        if [ -f "$DRAFT/journal_entry.md" ]; then
            split_journal "$DRAFT/journal_entry.md" "$work/subject" "$work/body" "$work/summary" || bad=1
        else
            echo "failed: journal_entry.md is missing; run begin again"; bad=1
        fi
    fi
    if [ "$bad" -eq 1 ]; then rm -rf "$work"; exit 1; fi

    if [ -f "$WC" ]; then
        split_old "$WC" "$work/old_a" "$work/old_b"
    fi
    [ -f "$work/old_b" ] || printf '%s\n%s\n' "$PART_B" "$PART_B_NOTE" > "$work/old_b"

    local now epoch iso name
    now=$(date -u '+%s %Y-%m-%dT%H:%M:%SZ')
    epoch=${now%% *}; iso=${now#* }
    name=$(basename "$WS")

    local snapf="" entf="" sumf=""
    if [ -s "$work/old_a" ]; then
        snapf="$work/snapshot"
        { printf '### %s — %s\n%s\n' "$iso" "$KEEP" "$SNAP_MARK"; sed 's/^\(.\)/  \1/' "$work/old_a"; } > "$snapf"
    fi
    if [ "$journal" = yes ]; then
        entf="$work/entry"; sumf="$work/summary"
        { printf '### %s — %s\n' "$iso" "$(cat "$work/subject")"; cat "$work/body"; } > "$entf"
    fi
    build_part_b "$work/old_b" "$sumf" "$snapf" "$entf" "$work/new_b"

    {
        printf '# Working Context — %s\n' "$name"
        printf '_Last updated: %s_\n' "$iso"
        printf '<!-- checkpoint written by atwz_checkpoint_write.sh; epoch=%s -->\n' "$epoch"
        printf '\n%s\n_Checkpoint trigger: %s_\n\n' "$PART_A" "$trigger"
        awk '{ L[++n] = $0 } END { while (n > 0 && L[n] !~ /[^ \t\r]/) n--; for (k = 1; k <= n; k++) print L[k] }' "$DRAFT/part_a.md"
        printf '\n'
        cat "$work/new_b"
    } > "$work/assembled" || { echo "failed: could not assemble the new file"; rm -rf "$work"; exit 1; }

    local rotated
    rotated=$(rotate_part_b "$work/assembled" "$WS/working-context.archive.md" "$work/rotated" "$iso" "$lang")
    if [ "${rotated:-0}" -gt 0 ] 2>/dev/null; then mv -f "$work/rotated" "$work/assembled"; else rotated=0; fi

    local tmp
    tmp=$(mktemp "$WS/.working-context.md.XXXXXX") || { echo "failed: mktemp in $WS"; rm -rf "$work"; exit 1; }
    if [ -f "$WC" ]; then
        cp -p "$WC" "$tmp" 2>/dev/null || true    # copies the mode; content is replaced next
    else
        chmod "$(file_mode_for_new)" "$tmp" 2>/dev/null || true
    fi
    # mv retried once after 1 s: on Windows replacing a file that another process has open can fail briefly
    if ! cat "$work/assembled" > "$tmp" || { ! mv -f "$tmp" "$WC" && { sleep 1; ! mv -f "$tmp" "$WC"; }; }; then
        rm -f "$tmp"; rm -rf "$work"
        echo "failed: could not replace $WC; the old file is unchanged and the drafts are kept"
        [ "$rotated" -gt 0 ] && echo "note: $rotated entries were already copied to working-context.archive.md; they are still in $WC too"
        exit 1
    fi
    rm -rf "$DRAFT"
    [ "$rotated" -gt 0 ] && echo "rotated $rotated entries to working-context.archive.md"

    if [ -f "$SCRIPT_DIR/atwz_checkpoint_git.sh" ]; then
        bash "$SCRIPT_DIR/atwz_checkpoint_git.sh" save "$WS"
    fi
    echo "written $WC sections=9 journal=$journal"
}

# ---------------------------------------------------------------- verify
cmd_verify() {
    [ $# -eq 1 ] || usage
    check_ws "$1"
    if [ ! -s "$WC" ]; then echo missing; exit 1; fi
    awk -v secs="$SECTIONS" '
    BEGIN { ns = split(secs, S, "|") }
    {
        t = $0; sub(/\r$/, "", t); sub(/[ \t]+$/, "", t)
        if (t ~ /^## Part B/) inB = 1
        if (!lu && t ~ /^_Last updated:/) { lu = 1; v = t; sub(/^_Last updated:[ \t]*/, "", v); sub(/_$/, "", v) }
        if (NR <= 5 && t ~ /^<!-- checkpoint written by atwz_checkpoint_write\.sh; epoch=[0-9]+ -->$/) ep = 1
        if (!inB) for (i = 1; i <= ns; i++) if (t == S[i]) got[i] = 1
    }
    END {
        p = ""
        if (!lu) p = p "; no _Last updated line"
        else if (v !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]Z$/) p = p "; _Last updated is not YYYY-MM-DDTHH:MM:SSZ (" v ")"
        c = 0; for (i = 1; i <= ns; i++) if (got[i]) c++
        if (c < ns) p = p "; Part A has " c " of " ns " sections"
        if (!inB) p = p "; no Part B"
        if (p != "") { print "incomplete: " substr(p, 3); exit 1 }
        suf = (ep ? "" : " written_by_hand")
        print "ok last=" v suf
    }' "$WC"
}

[ $# -ge 1 ] || usage
cmd="$1"; shift
case "$cmd" in
    begin)  cmd_begin "$@" ;;
    finish) cmd_finish "$@" ;;
    verify) cmd_verify "$@" ;;
    *) usage ;;
esac
