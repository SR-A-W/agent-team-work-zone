---
name: prepare-restart
description: >
  Before the user restarts, upgrades or closes the session: have every online teammate
  checkpoint, check that each file landed, and only when all are confirmed tell the user it is
  safe to restart. Lead session only. The lead calls it itself: when the user says they will
  restart, upgrade, shut down or close the session, or when an update notice or upgrade output
  appears in the session.
disable-model-invocation: false
allowed-tools: Read Bash SendMessage ToolSearch CronCreate CronDelete ListAgents TaskStop
---

# `/prepare-restart` — Check before a restart

When the session ends, every teammate ends with it; next time they can only be restored from the `working-context.md` on disk. Before the user restarts, this skill has every online teammate write down its current state, checks each file, and **only when all are confirmed** tells the user it is safe to restart.

This skill restarts nothing, benches nobody, and does not edit the registry.

## Identity precheck

You should be a team lead (workstation ending in `_team`, containing `roundtable/` and `TEAMMATE_INFO.json`). If not → stop and tell the user this skill is for the lead session only. A flat workstation (no teammates) → tell the user "no teammates, you can restart" and stop.

## Step 1: List the teammates

1. Read `<project root>/_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json` and take the members whose `status` is active or idle (the registry description treats idle as active); skip benched ones (they wrote a final checkpoint when benched). Empty list → do item 4 first; if there are no temporary teammates either, tell the user "no online teammates, you can restart" and stop.
2. Note the current time `T0`: once as `date -u +%s` and once as `date -u +%Y-%m-%dT%H:%M:%SZ`.
3. Each teammate's absolute workstation path is `<project root>/_agent_team_work_zone/<SELF>_team/teammates/<name>` (`<project root>` = the absolute directory that contains `_agent_team_work_zone/`).
4. Also use ListAgents to see whether any name under Teammates is still running but not in the registry. If so, list each one for the user: they are temporary teammates, they will not be restored after the restart, and anything they have not written to disk will be lost; the user decides whether to TaskStop them first or leave them. (ATWZ names three kinds of agent: a *registered teammate* has a workstation and a registry entry; a *temporary teammate* is an Agent call with `name` that has neither; a *subagent* is a call without `name`. Claude Code calls both of the first two 'teammates'.) If ListAgents or TaskStop is a deferred tool, load it first with ToolSearch (`select:ListAgents,TaskStop`).

## Step 2: Send the request

Send everyone on the list the same message:

```
The session is about to restart. Run /checkpoint now (trigger: lead_request), then
send your confirmation line "Checkpoint written by …" to team-lead with SendMessage
(plain output does not reach me). Do not start new work.
```

- The `/remote-collab` watcher (name ending in `-remotewatch`) gets its own minimal-checkpoint request instead, and is not asked to delete its scheduled task (scheduled tasks end with the session anyway):

  ```
  The session is about to restart. Do your minimal checkpoint now (Part A only:
  atwz_checkpoint_write.sh begin … --no-journal, then finish), then send your
  confirmation line to team-lead with SendMessage (plain output does not reach me).
  Keep your scheduled task; do not delete it.
  ```
- If SendMessage returns an error saying no agent of that name is addressable or reachable (seen so far: `No agent named 'X' is currently addressable` and `No agent named 'X' is reachable.`; treat any future wording with that meaning the same way), record that teammate as "no longer online" and do not wait for it.
- After an in-process teammate has been ended with TaskStop or shut down, a message to its name does not report "not addressable": it restarts the teammate with its earlier conversation (tested on Claude Code 2.1.316). Teammates stopped by `/bench-teammate` are already benched and not on the list; if an active teammate had in fact been stopped, this message restarts it, and it can still write its checkpoint, which is acceptable. When the SendMessage result says "resumed it as an in-process teammate", note it, and say in the report that it wrote its checkpoint after being restarted.

## Step 3: Set a one-off reminder, then end the turn

1. The three Cron tools (CronCreate, CronList, CronDelete) are deferred tools: load them with ToolSearch first (`select:CronCreate,CronDelete`), then call them.
2. Work out the local time 10 minutes from now (cron uses local time):

       date -d '+10 minutes' '+%M %H %d %m' 2>/dev/null || date -v+10M '+%M %H %d %m'

   The four numbers are minute, hour, day, month; drop leading zeros and build `"<minute> <hour> <day> <month> *"`.
3. `CronCreate` with that `cron` expression, `recurring: false`, and this `prompt`, verbatim:

   ```
   The wait for the pre-restart check is over: handle the teammates with no receipt yet as in step 5 of the prepare-restart skill.
   ```

   (It does not start with `/`: in the lead session, a prompt starting with `/` is run as a command when it fires (tested on Claude Code 2.1.316). A one-off reminder fires on time in an idle lead session; when the lead is busy, the reminder that came due waits until the turn ends and is then delivered, not lost (same test).) Note the job ID it returns.
4. End the turn and wait for the receipts. **Never wait inside the turn** (no `sleep` loop, no chain of checks): until your turn ends, the receipts cannot come in.

## Step 4: For each receipt

For the teammate that replied, run:

    bash "<project root>/_agent_team_work_zone/resources/scripts/atwz_checkpoint_write.sh" verify "<absolute path of its workstation>"

- `ok last=<time>` and that time is not earlier than `T0` → "confirmed".
- `ok` but earlier than `T0` → "receipt arrived but the file was not updated"; `incomplete: …` → "file incomplete". Reply asking it to do `/checkpoint` once more (begin and finish, as `/checkpoint` says), and wait for its receipt.
- Do not relay each receipt to the user; report once, when everyone is confirmed.

## Step 5: Finish

**All confirmed** → `CronDelete` the reminder, then tell the user (this is the only place in this skill that may say it is safe to restart):

```
All N teammates have checkpointed and their files are checked; you can restart now. After the restart, run /reactivate-team to bring the team back.
```

If this team has a `remote_collab.json` with `watch_mode` `"script"` (background-script mode), add: "The background check ends with the session; /reactivate-team starts it again."

**The reminder fires and someone is still not confirmed** → tell the user which teammates, and for each which case it is:

- "no longer online" (the error said it could not be found): after the restart it is restored from the version on disk (give the `last=` time from `verify`, or `incomplete` / `missing`);
- addressable but no receipt: it may be in a long turn, waiting on a permission prompt, or stuck — these cannot be told apart from here;
- receipt arrived but the file was not updated or is incomplete: say what is missing.

Then ask the user to choose: **wait a little longer** (set another 10-minute one-off reminder and go back to item 4 of Step 3), or **restart now** (these teammates are restored from the older version on disk). Say it is safe to restart only after the user has explicitly chosen "restart now".

Until then, never tell the user "you can restart" or "no need to wait".

## Do not

- Do not write or edit a teammate's workstation files (work rule 1); `verify` only reads.
- Do not wait for receipts inside your turn.
- Do not say it is safe to restart before everyone is confirmed (or the user has explicitly chosen "restart now").
