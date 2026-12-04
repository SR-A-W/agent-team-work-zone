---
name: reactivate-team
description: >
  Team lead invokes after session restart: reads TEAMMATE_INFO.json to rebuild the team by
  using the Agent tool to spawn fresh sessions for each active teammate (each restored teammate keeps its name from the registry, <slug>-<role>; permission mode inherits the lead, not set per-teammate at spawn),
  guiding each to read its workstation's working-context.md (Part A snapshot + Part B work journal)
  to self-recover state. No-arg invocation wakes only active/idle and **skips benched** (temporarily
  offline); `/reactivate-team <name>` wakes back one specified (usually benched) teammate. This is the
  ONLY way to "recover a team across sessions" — Claude Code does not auto-respawn teammates.
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Bash Agent
---

<!--
[KEEP IN SYNC WITH /checkpoint]
working-context.md is two parts: Part A = the 9-section current-state snapshot; Part B =
an append-only work journal. The structure this skill guides a fresh teammate to read
(Part A 9 sections + Part B journal) must exactly match what /checkpoint writes. If you
change any section name/number/semantic, or Part B's existence/read-shape, also update
resources/skills/checkpoint/SKILL.md.
-->

# Reactivate Team — Rebuild the team and have each teammate self-recover

## Identity precheck

**Must be invoked in team lead context.** Determine:

1. First infer from conversation context — are you already clear you're the team lead? (workstation directory ends in `_team` with `roundtable/`, `TEAMMATE_INFO.json`)
2. If inference fails → Glob `_agent_team_work_zone/*_team/README.md`, read READMEs to match conversation history
3. If **not** a team lead → **stop immediately** and inform the user: "This skill is only usable in team lead context. Currently a flat workstation / teammate."

## Invocation forms: no-arg full restore vs. single named wake

This skill has two invocations:

- **`/reactivate-team` (no arg)** — the standard full restore after a session restart: wakes all teammates with `status ∈ {active, idle}`, **skipping `benched`** (temporarily offline). This is the default.
- **`/reactivate-team <name>` — wake back one specified teammate** (typically to bring a `benched` one back, or to force a single rebuild of an active one): spawn just that one name (Step 3). On success, if it was `benched`, flip it back to `active` and clear `benched_at` / `bench_reason` (see Step 4).
  - **No team-registration preprocessing (CC ≥2.1.178)**: just spawn directly. The session-level team is auto-managed by Claude Code; there is no need (and no way) to `TeamCreate`/`TeamDelete` — waking one named teammate won't disturb the other still-live teammates in this session.

> **Who decides to wake a benched one**: deciding whether to wake a benched teammate is the **team lead's standing management judgment** (see the README work rules) — at any point (especially when assigning work / before starting a task) where the lead finds it needs a benched specialty, it proposes to the user, and after consent (or the user naming it directly) executes via `/reactivate-team <name>`. **The no-arg invocation never auto-wakes benched, and never has the user pick from a list** — the status table is a black box to the user.

## Premise: how to judge whether a teammate is alive

**Core rule (time-ordering, not file-checking)**:

> A teammate is alive if and only if it was spawned by **the current, uninterrupted lead session** and the session has not restarted since. Any session restart (SSH drop / tmux crash / `/resume` / process exit) ⇒ all teammates of that team are necessarily dead, no exceptions.

Reframe the judgment from "let me check a file to see if it's alive" into a time question: **were these teammates spawned in MY current life? No → all dead, must reactivate.** Never judge liveness by checking files.

### Four "non-evidence" traps (named one by one)

The following are **all invalid** and cannot be used to infer that a teammate is alive:

1. **A member entry for it exists in `config.json` / any on-disk team file** → ✗
   An on-disk team file records historical registration, not whether any process is alive. (CC ≥2.1.178: the session-level team is auto-created and auto-cleaned by Claude Code and is not retained across sessions — but you still **cannot** infer liveness from any disk file; the only authoritative signal is a SendMessage receipt within the same session.)

2. **Its message is in the inbox (read or unread)** → ✗
   `inboxes/` are disk-residue files, not cleaned per session; a dead team's messages can linger for days. Reading an old message **does not mean it just replied** — this is the biggest misjudgment trap.

3. **`status:active` in `TEAMMATE_INFO.json`** → ✗ (**the most common and most absurd misjudgment**)
   `TEAMMATE_INFO.json` is a lead-maintained static file with zero connection to any runtime process. `status:active` is just the lead's subjective marker from its last operation, unrelated to whether the teammate is actually alive.

4. **The teammate produced output but not via SendMessage** → ✗
   A plain reply does not cross the agent boundary — the lead simply cannot see a teammate's ordinary output. That output exists only in the teammate's own session context, invisible to the lead.

### The only reliable positive liveness signal

**Receiving that teammate's SendMessage reply within the current session.**
An active ping (SendMessage → wait for the other side's SendMessage receipt) is the only reliable way to confirm a teammate is currently alive. No receipt = liveness unknown = treat as dead.

### Receipts expire; the common failure isn't user misuse — it's the lead assuming teammates are still alive

In practice it's almost never "the user mis-invoked `/reactivate-team`" — it's the **lead failing to confirm at the moment and still believing teammates are alive**, treating a receipt from several turns ago (or `TEAMMATE_INFO.json`'s `status:active`) as the current reality. Hold two rules:

- **A receipt is a point-in-time signal and EXPIRES**: alive several turns ago does **not** mean alive now — one teardown / restart in between wipes them all. **Every** time you make a live/dead judgment (**including the inverse "they're alive, no need to reactivate"**), you must **re-verify on the spot and NEVER rely on an earlier receipt**.
- **The fastest, hardest liveness check = throw a ping and read the `SendMessage` return** (no slow "no reply within a window" waiting):
  - returns `success:true` (`Message sent to X's inbox`) → the registration exists; but you still need a **reply** to confirm liveness.
  - returns an error saying no agent of that name is addressable or reachable (seen so far: `No agent named 'X' is currently addressable` and `No agent named 'X' is reachable.`; treat any future wording with that meaning the same way) → **registration is gone = definitively dead** (instant, synchronous).
  - **earlier sends succeeded, now they fail** = a teardown happened in between, the prior "alive" is void, you must reactivate.

### Compaction ≠ restart; when you suspect death, ping before concluding

**Context compaction happens in the same process and does NOT kill teammates** — ones spawned earlier are usually still alive after a compaction. So "session restart ⇒ all dead" applies only to a **genuine restart** (startup / resume / process exit), **not to compaction**. The `SessionStart` hook now branches its text on `source` (on compact it says "likely still alive, ping first"), but **whatever the hook says**: before reporting a teammate as dead to the user, or deciding to reactivate, **first ping and wait for a receipt this session** — that is the only authoritative criterion. Do not report the conservative default ("assume dead") as established fact.

---

## Flow

> **No more Step 0 (CC ≥2.1.178)**: the old version needed to first `TeamDelete` → `TeamCreate` to rebuild team registration and clear leftover ghosts; those two tools have been **removed** in 2.1.178. The new version **automatically** creates a unique session-level team (named like `session-<id>`) when each session starts, and **automatically cleans up** teammates on exit, so the disk no longer accumulates dead-member ghosts. Reactivate therefore **starts directly at Step 1** — read `TEAMMATE_INFO.json`, confirm, and spawn each one via `Agent(...)`, with no team-registration preprocessing at all. When spawning, **do not pass `team_name`** (it is ignored); the teammate is auto-joined into the current session-level team by `Agent`.

### Step 1: Read TEAMMATE_INFO.json

Path: `_agent_team_work_zone/<your_team>/TEAMMATE_INFO.json`

**First action — verify it parses**: **before** reading `active_teammates`, run, in one Bash command:

```bash
_root='<project root>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # on Windows, use the jq.exe the installer put there; <project root> = absolute path of the directory containing _agent_team_work_zone/, pasted as is (backslashes are fine)
jq empty < "<path>"
```

(Another way: Windows PowerShell: `Get-Content -Raw -Encoding utf8 <path> | ConvertFrom-Json | Out-Null`.) **"Command not found" (for example `jq: command not found`) is not a parse failure**: make jq available (or add the PATH line above) and run it again. On a parse failure → **stop immediately, spawn NO teammate**, and follow "If TEAMMATE_INFO.json is malformed" below for recovery pointers. Only continue once it parses. (Otherwise a broken JSON surfaces only after spawn — by which time the machine has restarted and the teammates are already all dead: the detection point sits after the irreversible step.)

**No-arg invocation**: from `active_teammates`, filter the **wake set** = `status ∈ {active, idle}` (**excluding `benched`**; `failed_to_reactivate` is the user's call to retry, not auto-included by default):
- File does not exist → tell the user "This team has never spawned a teammate (TEAMMATE_INFO.json does not exist)"; exit
- File exists but the wake set is empty → wake no teammate: skip Steps 2–4, but **still do Step 4b and Step 5** (in background-script mode there is no watcher, and when every other teammate is benched, only Step 4b restarts the background check). The Step 5 report says "No active teammates to restore (all may be offboarded or benched)", appends a read-only FYI if benched exist (see Step 2), then gives the result of Step 4b or why it did not resume; leave that line out when Step 4b had nothing to do
- Wake set non-empty → continue

**`/reactivate-team <name>` named invocation**: locate `<name>` directly in `active_teammates` (whatever its status — active / idle / benched / failed_to_reactivate); not found → tell the user that name isn't in active_teammates (may be offboarded); exit. The wake set = just this one.

### Step 2: Show status to user

List each active teammate's info:

```
Team: <team_name>
Teammates to restore (status ∈ active/idle): N

1. <name>
   - Role source: <role_source.type> (<path or subagent_name>)
   - Model: <model>
   - Originally spawned: <spawned_at>
   - Last checkpoint: <the `last=` value from `verify` (below), plus how long ago | "incomplete: <what is missing>" | "never checkpointed" (`missing`)>
   - Previously revived: <revived_count> times
   (for the /remote-collab watcher, add after its name: "(the /remote-collab watcher; scheduled checks resume automatically after it is restored)")

2. <name>
   ...

[FYI — shown only if benched exist; read-only, no confirmation required]
Also K benched teammate(s) (temporarily offline, not woken this run): [<benchedA>, <benchedB>]
To bring one back, just tell me and I'll restore it with /reactivate-team <name>.

Confirm to begin reactivation?
(I'll spawn a new session for each teammate to restore, guiding it to read working-context.md
to self-recover. If some teammate's last checkpoint is old, it may not fully recover —
please decide whether to proceed for such teammates.)
```

> **Source of "Last checkpoint"**: before listing, run for each teammate in the wake set
>
>     bash "{project_root}/_agent_team_work_zone/resources/scripts/atwz_checkpoint_write.sh" verify "<absolute path of its workstation>"
>
> It prints one line: `ok last=<time>` (the file's `_Last updated:` value, which `/checkpoint`'s script writes; ` written_by_hand` is appended for a file written before the script existed — that is fine), `incomplete: <what is missing>`, or `missing`. Show `last=` as the last checkpoint time; mark `incomplete` and `missing` in the list. The teammate is not online at this point, so reading its file is not "reading it while it works". A teammate **no longer** writes `last_checkpoint_at` into `TEAMMATE_INFO.json` (removed in schema v2 — see `docs/teammate_info_schema.md`); a legacy field left on old installs is **tolerated but ignored**.

> The benched line is purely informational — **do not** have the user pick which to wake here, and **do not** count benched in the "confirm reactivation" scope.

Wait for user confirmation. **Do not proceed without consent** — each Agent tool invocation costs tokens.

### Step 3: Reactivate one by one

For each teammate in the **wake set** (Step 1 already filtered it by invocation form — no-arg = `status ∈ {active, idle}` in array order; named = just that one):

Temporary teammates are not in the registry, so this skill does not restore them; for a temporary teammate that was not finished before the restart, only what it wrote to disk remains. (ATWZ names three kinds of agent: a *registered teammate* has a workstation and a registry entry; a *temporary teammate* is an Agent call with `name` that has neither; a *subagent* is a call without `name`. Claude Code calls both of the first two 'teammates'.)

**3.1 Prepare spawn prompt** (key: guide the teammate to read its workstation and self-recover). Fill `{last_checkpoint_time}` with the file's `_Last updated:` value (the `last=` from Step 2), or `unknown` if there is none:

> **Fill in `{project_root}` with an ABSOLUTE path** — the absolute directory that contains `_agent_team_work_zone/` directly — normally the directory your own session was started in. `git rev-parse --show-toplevel` is only a hint: use its output only after checking that `_agent_team_work_zone/` is directly inside it, because when the project is a subdirectory of a larger repository it points to the outer repository. A teammate's working directory is not necessarily the project root (observed: a teammate process ran in `…/_agent_team_work_zone/<team>`) and `CLAUDE_PROJECT_DIR` is not set in its Bash, so relative paths in the prompt can fail — the `.started` write would then fail silently.

```
You are {name}, a teammate previously active on team '{team_name}'. Your previous
Claude Code session was terminated (not by shutdown_request — by session
interruption such as the team lead's session exiting). Claude Code does NOT
automatically preserve teammate state across sessions, so this is a fresh session
and you have no memory of your prior work.

Before doing anything else:

0. FIRST — before reading anything — record that you have started:
   date -u +%Y-%m-%dT%H:%M:%SZ > "{project_root}/_agent_team_work_zone/{team_name}/teammates/{name}/.started"
   (This lets the lead tell "never started" from "busy in a long turn". Write this file
   only here, once per spawn.) If this write fails, carry on, but end your receipt line
   with " .started write FAILED: <error>".
1. Read {project_root}/_agent_team_work_zone/{team_name}/teammates/{name}/README.md — your role definition
2. Read {project_root}/_agent_team_work_zone/{team_name}/teammates/{name}/working-context.md — your
   last checkpoint. It has TWO parts: Part A = a 9-section current-state snapshot (the
   authoritative "where things stand now"); Part B = an append-only work journal with
   recent conversation, verbatim key exchanges, and the last 3-4 dialogue turns. Read it
   with the Read tool as follows: read Part A in full; then keep reading until you reach
   the end of the file, because the newest Part B entries (and their verbatim tail) are
   at the end — older Part B entries in between may be skimmed. If a notice says only
   part of the file was shown, continue from the offset it gives. If Part B says older
   entries were moved to working-context.archive.md, do not read that file now; open it
   only when you need to look up an earlier decision, by date. (Older format with
   only 9 sections and no Part B is fine — just use the snapshot.) Trust this document —
   the previous spawn of you wrote it for you.
3. Read {project_root}/_agent_team_work_zone/{team_name}/teammates/{name}/commitments.md — outstanding
   promises you must honor. Read it to the end too (same method). Count (a) the entries
   still marked [open] / [进行中] whose reference date is more than 14 days ago (the
   reference date is the latest date in the brackets, e.g. a "kept" date, otherwise the
   entry's own date; an entry marked undated / 无日期 counts as overdue unless its brackets
   already hold a "kept" date, which then counts as usual), and (b) the
   entries with no status label at all (an older free-form style).
4. Optionally read {project_root}/_agent_team_work_zone/{team_name}/teammates/{name}/TODO.md and
   completed.md for additional context if working-context points to them.
5. If your README.md has an old full rules section (heading matches `## Work Rules` or
   `## 工作守则`, and it is NOT inside a <!-- TEAMMATE_RULES:START --> block): FIRST copy
   that old section exactly (from that heading through the next `## ` heading of the same
   level, or through end of file — heading included) to
   {project_root}/_agent_team_work_zone/{team_name}/teammates/{name}/README.md.teammate_rules.bak.<UTC timestamp>
   (timestamp from `date -u +%Y%m%d%H%M%S`) — it may contain your own notes written after
   the rules; THEN replace that old section with the content of
   {project_root}/_agent_team_work_zone/resources/teammate_rules.md; otherwise, if your README.md does NOT
   contain a <!-- TEAMMATE_RULES:START --> block, copy that block from the same file and
   append it to the end of your own README.md (you may only edit your own file).
6. Rule changes: if {project_root}/_agent_team_work_zone/{team_name}/RULES_LEDGER.md exists, read it; record every rule whose id is not yet in the "## Team rule changes" section of your README (create that section directly above the <!-- TEAMMATE_RULES:START --> line; if your README has no such line, put the section at the end of your README; never inside or below that block), and end your receipt line with " ACK <id>, <id>…" (or " Rules: up to date").

If working-context.md is missing, empty, has no "_Last updated:" line, has fewer than
the 9 Part A sections, or has no Part B, DO NOT invent content: still send the receipt,
and end its line with " Checkpoint incomplete: <what is missing>". The lead decides
what to do; wait for its message.

After reading, use the SendMessage tool to send the team lead exactly one line:
"Resumed from checkpoint at {last_checkpoint_time}. Ready. Model: <model name>, ID: <model ID>"
Quote the model name and ID exactly as your system prompt states them; if it does not
state them, write "Model: not stated" — do not guess. If step 5 made a backup, append
" Rules healed; old section backed up to <backup file>." to that same line. If you could
not read a file to the end, append " Unread: <file>" to that same line. If step 3 found
overdue entries, append " Overdue commitments: <count> (oldest <date>)" — <date> is the
date the oldest of them was made (the entry's own date, not a "kept" date), or "undated" / "无日期"
if that entry has none; if it found
entries without a status label, append " Unformatted commitments: <count>"; if a count is
zero, leave that part out. Right after the receipt, if you reported overdue or unformatted
commitments, send the lead ONE more SendMessage that lists them, one line each, copied
from commitments.md.
(A plain reply will NOT reach the lead — you MUST use SendMessage.)

Do NOT start any new work until the team lead messages you with the next task.
```

**3.2 Call the Agent tool** to spawn:

```
Agent(
    description="Reactivate <name>",
    subagent_type="<determined from role_source>",   # e.g., "general-purpose" / "tracker" / etc.
    model="<model from TEAMMATE_INFO.json>",
    name="<slug>-<role>",                            # critical: its name within the team (keep its name from the registry, <slug>-<role>)
    prompt="<the self-recovery spawn prompt above>"
)
# Note (CC ≥2.1.178): no longer pass team_name — it is ignored; the teammate is auto-joined into the current session-level team by Agent.
# Also do not pass mode: a teammate's permission mode can't be set per-teammate at spawn; it inherits the lead's current mode (for auto, put the lead in auto / set permissions.defaultMode:"auto").
```

**The model comes from the registry only**: re-spawning does not read `model_policy.json`, so existing teammates are not switched when the policy changes; no `effort` is passed either (it has no effect on teammates, whose effort level follows the lead). When the user asks in the conversation to switch a model, first change the registry as in the "Switching a teammate's model or effort" part of the lead README, then spawn.

**subagent_type selection rules**:
- `role_source.type == "subagent"` → `subagent_type: role_source.subagent_name` (reference generic subagent)
- `role_source.type == "archetype"` or `"tier2"` or `"inline"` → `subagent_type: "general-purpose"` (generic agent; role is injected via spawn prompt)

**3.3 Receive response + record result**:

Binary judgment:
- **Success**: received that teammate's SendMessage receipt in the current session (containing "Resumed from checkpoint at X. Ready.") → mark success
- **Failure / unknown**: no SendMessage receipt received (including timeout) → follow "No receipt after ~10 minutes" below, then warn the user and let the user decide (retry spawn / check working-context.md for damage / or /remove-teammate); **do not assume success**

**Model check (on success)**: the receipt ends with `Model: <name>, ID: <id>`, quoted by the teammate from its own system prompt. Record the ID in Step 4 as `model_resolved`. Compare it with the registry `model` and with the `Model` line of the teammate's README: an alias (`haiku` / `sonnet` / `opus` / `fable`) matches if the ID contains it (case-insensitive); a specific ID must be equal. On a mismatch, **flag it** in the Step 5 report — do not edit the registry `model` (it records what was requested; an alias may be intentional) and do not edit the teammate's README (rule #1; ask the teammate to correct it at its next /checkpoint). If the receipt says `Model: not stated` or has no ID, leave `model_resolved` unset and report "model unconfirmed". This is a **cross-check, not a guarantee** — the ID is self-reported from the system prompt.

**Rules backup (on success)**: if the receipt also says `Rules healed; old section backed up to <file>`, the teammate's README had an old rules section that was replaced; the backup holds that old section, including any user notes that sat after the rules. Mention it in the Step 5 report so the user can restore anything that was not a rule. If the receipt carries `ACK <id>` (for example `ACK R-20261004-1`), fill those rows in RULES_LEDGER.md.

**Incomplete checkpoint (on success)**: if the receipt ends with `Checkpoint incomplete: <what is missing>`, or Step 2's `verify` said `incomplete` / `missing`, the teammate is online but its file did not tell it everything. List it on its own line in the Step 5 report with what is missing, and suggest to the user: tell the teammate about its latest reports in the roundtable and its tasks in the registry, then ask it to run `/checkpoint` once. Do not assign other work before that.

**Unread files (on success)**: if the receipt carries `Unread: <file>`, the teammate did not finish reading that file. Before you assign any work, ask it to finish reading the file (from the offset the read notice gives) and to confirm.

**Overdue and unformatted commitments (on success)**: if the receipt carries `Overdue commitments: <count> (oldest <date>)` or `Unformatted commitments: <count>`, the teammate sends the list in one more message right after the receipt; read that message and rule on each entry: done, keep open, or void. Send the rulings to the teammate; it updates its own `commitments.md` and quotes your ruling (rule 1: you do not edit its files). "Keep open" is recorded with today's date on the entry, so it is not reported again for 14 days. Unformatted entries get rewritten in the standard format at the teammate's next checkpoint. List the counts in the Step 5 report.

**No receipt after ~10 minutes — find out why, never auto-respawn.** Before spawning, note the time of each Agent call (the "spawn time") to the second (e.g. `date -u +%s`; compare it with the `.started` mtime, `stat -c %Y`). Then, for a teammate with no receipt:
1. **If the team runs in tmux split panes (best-effort; skip it on Windows, which has no tmux)**: look up its pane — `jq '.members[] | {name, tmuxPaneId, backendType}' < ~/.claude/teams/<current session-level team>/config.json` — and read it with `tmux capture-pane -p -t <tmuxPaneId>`. That config file and field are Claude Code internals, not a documented interface: if the file or field is missing or the capture fails, go straight to step 2, and **never treat a failed lookup as evidence about the teammate**. If the pane shows a confirmation prompt, tell the user: "<name> is waiting on a confirmation in its pane — please confirm it there." Do not respawn.
2. **Check `teammates/<name>/.started`** (written by step 0 of the spawn prompt):
   - **absent, or its mtime is older than this spawn time** (a leftover from an earlier spawn) → the teammate never ran step 0: stuck on a startup confirmation or a tool-permission prompt, or the launch failed — or its step-0 write failed (a single missing file is weak evidence). Tell the user.
   - **present and newer than this spawn time, but no receipt** → it started and is working, possibly in one long turn (messages to a teammate reach it only when its turn ends — observed in split-pane mode on Claude Code 2.1.283; in-process mode untested). Wait, or check what it has produced (artifacts, `git log`).
3. **In every case, report to the user** with the possible causes (waiting on a confirmation, still busy, dead). **Never respawn automatically** — a second spawn of the same name while the first is still alive produces a suffixed `<name>-2` and two copies. Respawn only when the user says so.

> **Important**: disk artifacts (`working-context.md`'s content and mtime) only tell you the state **before** reactivate; they can NEVER serve as the criterion for whether **this** reactivate succeeded — spawn success or failure, these static files look the same and do not reflect this run's runtime fact. See this skill's opening "Premise" section.

### Step 4: Update TEAMMATE_INFO.json

For each woken teammate (success or failure), update:

- Success:
  - `spawned_at` → current time
  - `revived_count` += 1 (`revived_count` goes up by 1 only when the teammate's working-context.md is a real checkpoint, that is, it contains a line starting with `_Last updated:` (the placeholder created before a spawn has no such line).)
  - `status` set to `active` (if it was `benched` / `idle`, promote it too)
  - If it was `benched`: **delete** the `benched_at` and `bench_reason` fields
  - `model_resolved` → the model ID from the receipt (optional field; leave it unchanged if the receipt gave no ID)
- Failure:
  - `status` → `failed_to_reactivate`
  - Do not update spawned_at (if it was benched, keep the benched fields for a later retry)

Globally:
- `updated_at` → current time

jq example (for each successful teammate, replacing N=name) — **validated atomic write**: self-generated UTC timestamp + `jq --arg` (auto-escapes, so a stray ASCII quote in a free-text field can't break the JSON) + write to a temp file → `jq empty` parse-check → back up `.bak` → atomic `mv`; if any step fails, nothing is written and the original file is preserved.
```bash
_root='<project root>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # on Windows, use the jq.exe the installer put there; <project root> = absolute path of the directory containing _agent_team_work_zone/, pasted as is (backslashes are fine)
info=_agent_team_work_zone/<your_team>/TEAMMATE_INFO.json
# temp file next to the registry (atomic mv, no shared /tmp name), seeded with cp -p so the registry keeps its file mode
# revived_count goes up only when the workstation holds a real checkpoint
grep -q '^_Last updated:' "$(dirname "$info")/teammates/N/working-context.md" 2>/dev/null && inc=1 || inc=0
tmp="$(mktemp "$(dirname "$info")/.info.XXXXXX")" && cp -p "$info" "$tmp" \
  && jq --arg name "N" --argjson inc "$inc" --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
   '.active_teammates |= map(if .name == $name then .spawned_at = $ts | .revived_count += $inc | .status = "active" | del(.benched_at, .bench_reason) else . end) | .updated_at = $ts' \
   < "$info" > "$tmp" \
  && jq empty < "$tmp" \
  && cp "$info" "$info.bak" \
  && mv "$tmp" "$info" || rm -f "$tmp"
```
If the receipt gave a model ID, add `--arg mid "<ID>"` and `| .model_resolved = $mid` inside the same `if .name == $name then … end` branch.

### Step 4b: Resume remote collaboration

Do this only for a **no-argument call** (also when the wake set is empty, see Step 1); skip it for `/reactivate-team <name>` (`/remote-collab start` brings the watcher back with a single-name call and then sends the start message itself, so it is not sent twice). In Step 2 the watcher's entry already carries the note "scheduled checks resume automatically after it is restored", so the user's confirmation in Step 2 covers this step too; do not ask again.

Decide in this order:

1. `<team dir>/remote_collab.json` does not exist → skip this step. It exists but fails `jq empty` (in the same Bash command, put the PATH line first: the first line of this skill's code blocks) → skip this step, and add a line to Step 5: "remote_collab.json could not be parsed; scheduled checks did not resume".
2. `stopped_at` is not null → skip (the user stopped working together; the watcher is then benched, and a no-argument call does not wake it anyway).
2b. `watch_mode` is `"script"` (background-script mode) → no teammate is involved; skip items 3–6 below: do items 3 and 4 of the `/remote-collab start` precondition checks; if both pass → start a round of the background watch as in the "Background-script mode" section of `/remote-collab` (watch-stop first, then watch), and add a line to Step 5: "remote collaboration: background check started again (every <script_interval>)"; if either fails → do not start it, and give the reason in Step 5. Item 7 still applies. No `watch_mode`, or `"teammate"` → the existing checks below.
3. `watcher` is null (manual mode) → skip.
4. Look up the `watcher` name in the registry:
   - Not in the registry → skip, and add a line to Step 5: "the watcher in the configuration is not in the registry; to resume scheduled checks, run /remote-collab start".
   - Brought back by this run's Step 3 (receipt arrived) → go on to item 5.
   - This run failed to bring it back (`failed_to_reactivate`) → do not retry; Step 5 lists it under failures as usual, plus a line "scheduled checks did not resume".
   - `status` is benched (benched although `stopped_at` is null: usually the lead took it offline because its context was too long and the session ended before it was spawned again) → do not bring it back (a no-argument call never wakes benched teammates), and add a line to Step 5: "The watcher is temporarily offline, but working together has not stopped; to resume scheduled checks, say 'resume remote collaboration' and I will run /remote-collab start."
5. Do items 3 and 4 of the `/remote-collab start` precondition checks (fetch works; nobody else changed a team directory with our name on the remote). If either fails → do not send the start message; tell the user why in Step 5 (when item 4 fails, say that the renaming steps are in item 4 of `/remote-collab` start).
6. Both pass → send the watcher the start message from the "Spawn the watcher" section of `/remote-collab` (the interval is `interval` in the configuration), and wait for its line about the first check.
7. Do not rewrite the configuration, do not ask for push permission again, do not change the lead README (only `/remote-collab start` does these); leave `started_at` in the configuration as it is.

### Step 5: Report to user

Output summary:

```
Team <team_name> reactivated:

✅ Successfully resumed (N):
- <name1>: "Resumed from checkpoint at <ts>. Ready." — model ID: <id | unconfirmed>
- <name2>: ...

⚠ Model mismatch (only if any): <name>: registry `<model>` / README `<model>` vs reported `<id>`
⚠ Rules backup (only if any): <name>: old rules section saved to <file> — check it for your own notes
⚠ Unread files (only if any): <name>: <file> — asked to finish reading before any work
⚠ Checkpoint incomplete (only if any): <name>: <what is missing> — suggest: tell it its latest roundtable reports and registry tasks, then have it run /checkpoint
⚠ Overdue / unformatted commitments (only if any): <name>: <count> overdue (oldest <date the entry was made> | undated), <count> unformatted — ruled per entry: done / keep open / void

❌ Failed to reactivate (M):
- <name3>: <reason>

Status updated in TEAMMATE_INFO.json.
Remote collaboration (only when Step 4b ran or has a notice): scheduled checks resumed (every <interval>), first check: <result> | background check started again (every <script_interval>) | <why they did not resume>
Note: a teammate gets no checkpoint reminder during its first 15 minutes after reactivation
(on purpose: right now its whole state is its workstation files); reminders resume after that.

Next steps:
- For failed teammates, decide: (a) manual debug (check working-context.md for damage),
  (b) /remove-teammate, (c) /add-teammate to recruit anew
- All successful teammates are now idle awaiting your assignments. You can SendMessage
  them for next instructions, or have them /check-inbox first for unprocessed work.
```

## Special cases

### Ghost collision (dead member names lingering) — no longer happens on CC ≥2.1.178

Old version (CC ≤2.1.177): the on-disk `config.json`'s `members` array kept dead in-process member (ghost) entries from the previous session, and spawning with the original name got auto-suffixed `-2/-3`, causing name drift and `SendMessage` failing to find the teammate — the old version rooted this out with Step 0's `TeamDelete`→`TeamCreate` cleanup.

**CC ≥2.1.178 no longer has this problem**: each session's session-level team is **auto-cleaned** on exit, so the disk no longer accumulates ghosts; a new session spawning with the original name won't collide with leftovers and won't get suffixed. The skill has therefore **dropped Step 0**, and under the normal flow spawns get the original names back directly.

> If a name still occasionally gets suffixed (rare, e.g. spawning the same name twice within one session) → mark that teammate `failed_to_reactivate` and inform the user; or accept the new name and **update that member's name in TEAMMATE_INFO.json accordingly** (otherwise later `SendMessage` won't find it).

### If working-context.md is corrupted

Step 2's `verify` shows it before spawning, and the spawn prompt tells the teammate not to invent content but to end its receipt with `Checkpoint incomplete: <what is missing>` and wait for the lead. Handle it as "Incomplete checkpoint" in 3.3.

### If TEAMMATE_INFO.json is malformed

Stop reactivate, **spawn NO teammate** (avoid leaving a half-broken team), and tell the user "TEAMMATE_INFO.json parse failed". Do not attempt auto-repair — but give **concrete recovery pointers** (the detection point sits after the irreversible restart, so a ready-made restore command materially shortens the outage):
- If `TEAMMATE_INFO.json.bak` exists and parses (`jq empty < <path>.bak`; in the same Bash command, put the PATH line first: the first line of this skill's code blocks) → show the diff and give the restore command: `cp _agent_team_work_zone/<your_team>/TEAMMATE_INFO.json.bak _agent_team_work_zone/<your_team>/TEAMMATE_INFO.json` (the `.bak` is produced by the validated write path — see Step 4).
- Otherwise fall back to git: `git show HEAD:<relative-path>/TEAMMATE_INFO.json` (confirm it parses, then restore from it), and hand the command to the user.
- Have the user restore and confirm it parses, then re-run `/reactivate-team`.

### Terminal / tmux (only read if a spawn reports a tmux error, or you want to tune display/persistence)

> tmux is **not** a requirement for agent teams (Windows has no tmux, so in-process is the only display mode there) — in-process mode runs the full team feature set in any terminal. This section is only relevant if you hit the errors below, or want to change display/persistence; the normal flow **needs none of it**.

**What the two tmux spawn errors mean** (the hard version/environment check is handled by `bootstrap.sh`; this skill does **not** run checks itself):
- `Failed to create teammate pane: size invalid` → you're inside tmux, but the tmux version is too old (< 3.0). Upgrade tmux ≥ 3.0 (3.6a verified), or exit tmux and use in-process.
- `Could not determine current tmux pane/window` → the tmux on PATH differs from the one owning the current session (`$TMUX` socket) — multiple tmux installs coexist. Point PATH at the tmux that started the current session.
- bootstrap **pre-empts and diagnoses** both of these once you're inside tmux — if you see one, **re-run bootstrap** and follow its guidance.

**`teammateMode` (display mode, a settings.json field)**:

| Value | Behavior |
|---|---|
| `in-process` | all teammates in the main terminal; ↑↓ to navigate + Enter to view/message; works in any terminal. **Default (since CC v2.1.179)** |
| `auto` | inside a tmux session **or** iTerm2 → split panes; otherwise falls back to in-process |
| `tmux` | enables split panes; auto-detects whether to use tmux or iTerm2 |
| `iterm2` (CC v2.1.186+) | explicitly use iTerm2 native split panes (requires `it2` CLI) |

- `teammateMode` is a **user-level** setting (`~/.claude/settings.json`); you can also use `--teammate-mode` to override for a single session; split panes require tmux or iTerm2. **Don't hand-edit settings.json** — re-run `bootstrap.sh`'s "display mode selection" menu (it writes to the **global** `~/.claude/settings.json`).
- **Strongly recommended: run Claude Code inside a tmux session** (even with in-process display): when the terminal closes / SSH disconnects, tmux keeps the process alive and the session uninterrupted, **sparing you frequent `/reactivate-team` to rebuild the team**. Installing tmux or running inside tmux does not affect team functionality, but running inside tmux avoids losing the team on disconnect. See the tmux section of `docs/user_manual.md`.

## Don'ts

- **Do not** let old teammates and new teammates coexist during reactivate (chaos) — reactivate assumes old sessions are fully dead
- **Do not** modify any files under the teammate workstation (rule #1, especially working-context.md) — only the teammate itself may modify
- **Do not** reactivate too many teammates at once (>5) — each is an independent Agent call with linear token cost. For large teams, batch in groups.

## Why this skill exists

Claude Code's agent-teams feature **does not persist teammate sessions**. When the lead session crashes or exits:
- `~/.claude/teams/<team>/config.json` metadata remains
- `~/.claude/teams/<team>/inboxes/` mailbox remains
- **But all teammate sessions vanish**

This skill turns "recover team" from impossible (Claude Code can't) into possible, via the 3-step chain: "read TEAMMATE_INFO.json + Agent tool respawn + guide teammate to self-recover".

Related:
- Rule 13 (teammate workstation self-maintenance + checkpoint duty)
- `/checkpoint` skill (teammate writes working-context.md)
- `.claude/settings.json` `SessionStart` hook (lead reminded to run `/reactivate-team` on start)
- `docs/teammate_info_schema.md` (data structure reference)
