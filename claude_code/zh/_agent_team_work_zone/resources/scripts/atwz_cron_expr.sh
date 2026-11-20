#!/usr/bin/env bash
#
# atwz_cron_expr.sh — prints the cron expression for a recurring CronCreate task with a given interval,
# so that an agent copies it instead of working it out.
#
# Usage:
#   atwz_cron_expr.sh --interval <1-59m | 1h | 2h | 3h | 4h | 6h | 8h | 12h>
#
# Output (the second line only when needed):
#   cron | <5-field cron expression>
#   cron_note | <note>
# or, exit 2:
#   failed: interval must be 1-59 minutes or 1, 2, 3, 4, 6, 8 or 12 hours
#
# The expression is in local time (CronCreate uses the local timezone), starts from the current minute,
# and avoids minutes :00 and :30 (CronCreate asks for that when the time is not exact):
#   - minutes dividing 60 (2, 3, 5, …, 15, 20, 30): every m minutes, e.g. 30m at :07 → "7,37 * * * *";
#   - other minutes below 60 (e.g. 45m, 50m): once an hour, with a cron_note line;
#   - 1, 2, 3, 4, 6, 8, 12 hours: at the current minute every h hours, e.g. 6h at 14:07 → "7 2,8,14,20 * * *".
# Reads no configuration and does not touch git. For tests, ATWZ_CRON_NOW_MIN and ATWZ_CRON_NOW_HOUR
# replace the current minute and hour.
#
# This file is identical in the zh and en templates. Portable: bash 3.2 (macOS) and Linux.

set -u

usage() { echo "usage: atwz_cron_expr.sh --interval <1-59m | 1h | 2h | 3h | 4h | 6h | 8h | 12h>" >&2; exit 2; }
bad() { echo "failed: interval must be 1-59 minutes or 1, 2, 3, 4, 6, 8 or 12 hours"; exit 2; }

interval=""
while [ $# -gt 0 ]; do
    case "$1" in
        --interval) [ $# -ge 2 ] || usage; interval="$2"; shift 2 ;;
        *) usage ;;
    esac
done
[ -n "$interval" ] || usage

n="${interval%[mh]}"
case "$n" in ''|*[!0-9]*) bad ;; esac
n=$((10#$n))
case "$interval" in
    *h) m=$((n * 60)) ;;
    *m) m=$n ;;
    *) bad ;;
esac
[ "$m" -ge 1 ] || bad

cur_min=${ATWZ_CRON_NOW_MIN:-$(date +%M)}
cur_hour=${ATWZ_CRON_NOW_HOUR:-$(date +%H)}
cur_min=$((10#$cur_min)); cur_hour=$((10#$cur_hour))

# the current minute, moved off :00 and :30
off_min() { if [ "$cur_min" -eq 0 ] || [ "$cur_min" -eq 30 ]; then echo $((cur_min + 1)); else echo "$cur_min"; fi; }

if [ "$m" -eq 1 ]; then
    echo "cron | * * * * *"
elif [ "$m" -lt 60 ] && [ $((60 % m)) -eq 0 ]; then
    base=$((cur_min % m))
    v=$base; hit=no
    while [ "$v" -lt 60 ]; do
        if [ "$v" -eq 0 ] || [ "$v" -eq 30 ]; then hit=yes; fi
        v=$((v + m))
    done
    [ "$hit" = yes ] && base=$((base + 1))
    list=""; v=$base
    while [ "$v" -lt 60 ]; do list="${list:+$list,}$v"; v=$((v + m)); done
    echo "cron | $list * * * *"
elif [ "$m" -lt 60 ]; then
    echo "cron | $(off_min) * * * *"
    echo "cron_note | $interval does not divide 60; runs once an hour"
elif [ $((m % 60)) -eq 0 ]; then
    h=$((m / 60))
    case "$h" in 1|2|3|4|6|8|12) ;; *) bad ;; esac
    if [ "$h" -eq 1 ]; then
        echo "cron | $(off_min) * * * *"
    else
        list=""; v=$((cur_hour % h))
        while [ "$v" -lt 24 ]; do list="${list:+$list,}$v"; v=$((v + h)); done
        echo "cron | $(off_min) $list * * *"
    fi
else
    bad
fi
