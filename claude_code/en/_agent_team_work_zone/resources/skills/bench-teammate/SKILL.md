---
name: bench-teammate
description: >
  Temporarily take a teammate offline (benched): have it write a final checkpoint, close its
  session (after a restart, no-arg /reactivate-team will not wake it), but **keep its full record + workstation + docs**, and set its
  status to benched in TEAMMATE_INFO.json. Unlike /remove-teammate (permanent offboard), benched
  means "will come back" — wake it later with `/reactivate-team <name>`. Team lead invokes
  autonomously (after user consent). Only valid in team lead context.
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Grep Bash ToolSearch TaskStop
---

# `/bench-teammate` — Temporarily take a teammate offline (benched)

## When to use

Claude Code has no hard limit on the number of teammates, and an idle teammate uses nothing by itself. When a teammate is **not needed in the current phase**, bench it. This saves two things: after a restart, no-arg `/reactivate-team` does not wake it (waking one teammate costs at least about 70–80 thousand tokens to restore it); and it no longer gets idle-check reminders. Its workstation, docs, and record are all preserved, ready to be woken individually later.

- **bench vs remove**: `/remove-teammate` = permanent offboard (moved to `offboarded_teammates`, slim record, semantics "task done, not coming back"); `/bench-teammate` = temporary offline (**stays in** `active_teammates`, `status=benched`, full record, semantics "will come back").
- **Waking is the lead's standing judgment** (see README work rules): at any time (especially when assigning work / before starting a task) where a benched specialty is needed, propose it to the user and, after consent, wake it via `/reactivate-team <name>`.
- **The status table is a black box to the user**: bench / wake status fields are lead-maintained; the user only participates at the "propose—consent" level.

## Identity precheck

**First infer from conversation context**: you should already know you're the team lead (workstation ends in `_team`, contains `roundtable/` and `TEAMMATE_INFO.json`). **If inference fails**, follow `/evaluate-team`'s check logic. If not a team lead → **stop immediately** and tell the user this skill is only usable in team lead context.

## Step 1: Identify the teammate to bench + validate

Determine the name `<name>` from the user's description. Read `_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json` and validate:

- `<name>` is in `active_teammates` and `status ∈ {active, idle}` → benchable
- If `status` is already `benched` → tell the user "it's already benched, no need to repeat"; exit
- If not in `active_teammates` (maybe offboarded) → tell the user; exit

Confirm with the user (and ask for the bench reason, written to `bench_reason`):

```
Do you want to temporarily bench <name>?

Its current tasks:
- <list roundtable files to: <SELF>_team/<name> that are OPEN/IN_PROGRESS, and IN_PROGRESS from it>

When benching I will:
1. Ask it to write a **final checkpoint** (Part A snapshot + Part B work journal in working-context.md)
2. Close its session; after a restart, no-arg `/reactivate-team` will not wake it, and it no longer gets idle-check reminders
3. Keep its workstation/docs/record untouched
4. TEAMMATE_INFO.json: status → benched, record benched_at + reason (**still in active_teammates**)

Its unfinished work stays with its workstation and resumes when woken; if **someone is waiting on its output right now**, you may want to reassign those few items first — want me to list them so you can decide?

Bench reason (one line)? Confirm bench?
```

Wait for explicit consent + a reason.

> **Exception: when called by `/remote-collab`** (step 3 of stop, or the watcher's request to be spawned again on schedule), do not ask the user: the user already agreed when starting to work together, or by saying "stop working together". The reason is "remote-collab stopped working together" for stop, and "remote-collab scheduled respawn" for the respawn. Steps 2 and 3 are done as usual, with one difference: the final checkpoint request to the watcher asks for Part A only (see Step 2).

> **Current tasks**: benching presumes "will come back", so unfinished work **stays with the workstation by default** — no forced handoff (it resumes when woken). Only when others are **currently** blocked on its output do you reassign those items, à la `/remove-teammate` Phase 2 — otherwise leave them be.

## Step 2: Force a final checkpoint (Rule 1 + Rule 13)

**The final checkpoint must be written by the teammate itself** (rule #1 low coupling; the lead cannot write its workstation files). Two cases:

**(A) Teammate currently alive** (a SendMessage receipt was received this session): SendMessage it to checkpoint first:

```
You are being temporarily benched (not removed). Before I close your session, run
/checkpoint now to persist your final state — Part A snapshot AND a Part B journal
entry capturing recent context and your in-flight work, so the next time you're woken
you can resume cleanly. Your workstation at
_agent_team_work_zone/<SELF>_team/teammates/<name>/ will be fully preserved.
When done, send "Checkpoint written." to team-lead with SendMessage.
You do not need to send any structured shutdown reply: once you answer
"Checkpoint written.", I will end your session from my side.
```

Wait for its "Checkpoint written." receipt before Step 3.

> **The /remote-collab watcher** (`<slug>-remotewatch`): in the request above, replace "Part A snapshot AND a Part B journal entry" with "Part A only (as in your minimal checkpoint: atwz_checkpoint_write.sh begin … --no-journal, then finish); do not add a Part B entry". It is spawned again every 12 checks (about 6 hours at the default 30-minute interval), and a Part B entry each time would keep growing its workstation file, which it reads in again on every restore. On this request it first deletes its own scheduled task by ID, then deletes `loop_job` in its workstation (so that the respawned watcher counts rounds from 1), then checkpoints (the rule is in its watcher_rules.md).

**(B) Teammate already dead** (never woken this session after a restart, or stuck/unresponsive): no new checkpoint possible → use its last on-disk checkpoint and go straight to Step 3 (no session to close, since it isn't online). Tell the user "it will be marked benched at the state of its last checkpoint".

## Step 3: Close the session (only needed in case A)

After "Checkpoint written." arrives, end its session with TaskStop: `TaskStop` with `task_id` set to its name (for example `<slug>-<role>`). TaskStop may be a deferred tool: if it is not in your tool list yet, load it with ToolSearch first (query `select:TaskStop`). Do not send a structured shutdown request (shutdown_request) any more: the Claude Code documentation has no such message, the tool description marks it as a legacy interface, and without the exact form of the reply, some teammates do not send the structured reply and never shut down.

- **After stopping it, nobody sends a SendMessage to its name again**: a message to a stopped or shut-down teammate restarts it with its whole earlier conversation (tested on Claude Code 2.1.316, which returns "was not running; resumed it as an in-process teammate with N prior messages"). For a scheduled respawn this brings back exactly the long context it was meant to drop. So right after TaskStop do Step 4 (the registry); when it is to be spawned again, spawn it right away, without pinging it first.
- TaskStop reports an error (for example, no such name) → fall back to the structured shutdown request, and put the exact form of the reply in the message (without it, Haiku teammates often do not know how to send the structured reply):
  ```
  SendMessage(to="<name>", message={"type": "shutdown_request", "reason": "Benched; your checkpoint is written. To accept, call SendMessage with to=\"team-lead\" and message={\"type\": \"shutdown_response\", \"request_id\": \"<the request_id you received>\", \"approve\": true}. The message must be that object, not text."})
  ```
  Still no reply → tell the user its name and ask them to end it in the interface.
- Spawning it again under the same name afterwards does not get a `-2` suffix (seen in use many times; tested on Claude Code 2.1.316 with Haiku twice and Opus once).
- The scheduled tasks it created end with its session; the lead does not need to delete them (tested on 2.1.316 with in-process teammates; split-pane teammates not tested). The `/remote-collab` watcher still deletes its own task by the recorded ID before its checkpoint (see Step 2), and does not rely on this.

> Shutdown just ends that teammate's session. Under CC ≥2.1.178 the session-level team auto-cleans, so it **no longer leaves a ghost entry**; a later `/reactivate-team <name>` simply spawns it directly (no `TeamCreate`/`TeamDelete` preprocessing — those two tools have been removed).
>
> **Do not** hard-delete it from `TEAMMATE_INFO.json` or treat it as a permanent remove — bench only ends the session; the record and membership are preserved.

## Step 4: Update TEAMMATE_INFO.json

Path: `_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json`. Set `<name>`'s `status` to `benched`, write `benched_at` + `bench_reason`, **keep it in the `active_teammates` array with all other fields intact**. Update top-level `updated_at`.

jq example (if available) — **validated atomic write**: `jq --arg` auto-escapes (so a stray ASCII quote in a free-text field can't break the JSON) + a self-generated UTC timestamp; write to a temp file → `jq empty` parse-check → back up `.bak` → atomic `mv`; if any step fails, nothing is written. **Do not hand-write / hand-edit the JSON.**
```bash
_root='<project root>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # on Windows, use the jq.exe the installer put there; <project root> = absolute path of the directory containing _agent_team_work_zone/, pasted as is (backslashes are fine)
name="<name>"
reason="<bench reason>"
ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
info=_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json
# temp file next to the registry (atomic mv, no shared /tmp name), seeded with cp -p so the registry keeps its file mode
tmp="$(mktemp "$(dirname "$info")/.info.XXXXXX")" && cp -p "$info" "$tmp" \
  && jq --arg n "$name" --arg r "$reason" --arg ts "$ts" '
  .active_teammates |= map(
    if .name == $n then .status = "benched" | .benched_at = $ts | .bench_reason = $r else . end
  ) | .updated_at = $ts
' < "$info" > "$tmp" \
  && jq empty < "$tmp" \
  && cp "$info" "$info.bak" \
  && mv "$tmp" "$info" || rm -f "$tmp"
```

**Never** delete / alter its workstation directory `teammates/<name>/` (working-context.md, completed.md, commitments.md, README.md, TODO.md all preserved as-is).

## Step 5: Report completion

```
✅ <name> temporarily benched

- Final checkpoint: <written / reused last (teammate was dead)>
- Session: <closed / was not online>
- Workstation: fully preserved at teammates/<name>/
- TEAMMATE_INFO.json: status → benched (still in active_teammates), reason: <reason>

Currently online teammates: <remaining active/idle list>
Benched (temporarily offline): <benched list>

Wake it back with `/reactivate-team <name>` when needed.
```

## Notes

- **Bench is a neutral process**, no punitive meaning — just phased dormancy: no cost to restore it at a restart, and no idle-check reminders.
- **The final checkpoint is written by the teammate itself** (Rule #1): the lead does not write its workstation files; if the teammate is dead, accept reusing its last checkpoint.
- **Workstation/record always preserved** — this is the core difference between bench and remove.
- **No handoff by default**: unfinished work stays with the workstation and resumes when woken; only reassign the few items others are currently blocked on.
- **Don't let the user touch status fields**: bench / wake is a lead-maintained black box; the user only consents at the conversation level.
- Related: `/reactivate-team <name>` (wake), `/remove-teammate` (permanent offboard), `docs/teammate_info_schema.md` (benched status & fields), Rule 13.
