---
name: checkpoint
description: >
  Teammate persists current work state to its workstation's working-context.md: Part A
  current-state snapshot (overwrite) + Part B work journal (append; recent conversation and
  verbatim key exchanges), and appends completed.md as needed. Triggered automatically by the
  TeammateIdle hook (gate on the time the checkpoint script records + exit 2 reminder), or by explicit lead
  request, or manually. **Not /compact** — does not destroy current context. Rule 13 mandates
  that teammates call this skill regularly.
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Bash
---

<!--
[KEEP IN SYNC WITH /reactivate-team]
working-context.md is now two parts: Part A = the 9-section current-state snapshot below
(overwrite); Part B = an append-only work journal (recent conversation + verbatim key
exchanges + last 3-4 turns). Any change to Part A's section names/numbers/semantics, AND
the existence/read-shape of Part B, must be mirrored into resources/skills/reactivate-team/SKILL.md
— it is the reader on the other side, guiding a fresh teammate to read both parts to recover.
The fixed text of the nine Part A headings and of the Part A/B heading lines also lives in
resources/scripts/atwz_checkpoint_write.sh (which writes and checks the file): change one,
change the other.
-->

# Checkpoint — Externalize Working Context

## Critical Constraints

- **Never call `/compact`** or any command that modifies the current context window. This skill is **non-destructive** — it only reads from live context and writes to `working-context.md`. The current session's context must remain intact.
- **working-context.md is two parts**: **Part A — Current-State Snapshot** (9 sections, **overwritten/regenerated every time**, correctable) + **Part B — Work Journal** (append-only, **one timestamped entry appended each time**, forming a continuous work history).
- **The structure and the timestamp are written by a script, not by you**: `atwz_checkpoint_write.sh begin` creates two small drafts; you fill them; `atwz_checkpoint_write.sh finish` checks that nothing is missing and only then assembles the new `working-context.md`. You never edit `working-context.md` itself, and you do not need to read the whole old file. If `finish` finds a problem, the old file stays exactly as it was. **Do not rewrite or delete Part B's historical entries**; the one change to an old entry — demoting the previous entry's verbatim turns to a summary — is done by `finish` from the one sentence you write in the draft.
- Write path: `_agent_team_work_zone/<team_name>/teammates/<self_name>/working-context.md`. Know your name from conversation context (it was in the spawn prompt; do not rely on environment variables).
  - Here `<team_name>` means the **workstation directory name** (of the form `architect_team`), **not** the `Agent` tool's `team_name` parameter (which CC ≥2.1.178 ignores). Under the new naming, your name is of the form `<slug>-<role>`, and the workstation directory = `${name%%-*}_team` (the slug before the first hyphen in your name, plus `_team`); if the spawn prompt still carries a team_name, it is merely redundant — derive from your name instead.

## Identity precheck

Before starting, confirm you are a teammate (not the lead):

- Your workstation should be at `_agent_team_work_zone/<team_name>/teammates/<self_name>/` (under the teammates subdirectory)
- If you are the team lead (workstation directly at `_agent_team_work_zone/<name>_team/`), **this skill does not apply** — leads don't use /checkpoint; leads track team state via TEAMMATE_INFO.json
- **Confirm this workstation is actually yours (fail-closed, defense-in-depth)**: (a) your identity comes from **your own spawn prompt**, not from a hook reminder's text. Your spawn prompt was sent to you by /spawn-team, /add-teammate, /reactivate-team or /quickstart, gives your workstation path, and has you write `.started`. If you hold no such spawn prompt, you are not a registered teammate: do not run this skill, write nothing, and tell whoever spawned you; (b) a `README.md` exists at the target `teammates/<self_name>/` naming you. If the *only* reason you are running `/checkpoint` is a reminder naming a workstation you cannot independently confirm is yours — e.g. you were spawned as a subagent by a teammate and have no workstation of your own — **REFUSE, write nothing, and report back to whoever spawned you.**

## Flow

### Step 0: Start the drafts

Run, with the ABSOLUTE path of your workstation (your spawn prompt gives it; never use a relative path — your working directory is not necessarily the project root). Keep the path as given, inside the quotes: on Windows it may be written `C:\…`, and without quotes bash drops the backslashes; the script converts the form itself:

    bash "<workstation>/../../../resources/scripts/atwz_checkpoint_write.sh" begin "<workstation>" --trigger <task_completed|idle|manual|lead_request> --lang en

It prints the paths of two drafts in `<workstation>/.checkpoint_draft/`: `part_a.md` (the nine Part A headings, each followed by `(to fill)`) and `journal_entry.md` (the subject, the four journal items, and one line for the summary of the previous entry's verbatim turns). You do not need to read the whole old `working-context.md`; only if you want last time's Part A for reference, read it from the top down to the `## Part B` line.

### Step 1: Silent analysis

Before writing, silently perform the following analysis (do not output to the user):

1. **Temporal scan**: walk from the last checkpoint (or from spawn, if this is the first) to now. For each meaningful event identify:
   - The current task being worked on
   - Decisions made and their rationale
   - Files modified (full paths + change nature)
   - Errors encountered and their resolution
   - Explicit instructions from the lead or peer teammates you must continue honoring
   - Commitments you made to others
2. **Additionally extract for the Part B work journal** (new — do not skip):
   - **Recent conversation summary**: since the last checkpoint, the key exchanges with lead / peers / user (who said what, what was agreed)
   - **Verbatim key exchanges**: at important decisions / instructions / requirements, mark the exact wording to **quote verbatim**
   - **Last 3-4 turns**: lock the last 3 (or 4) turns of lead↔you and user↔you dialogue, **ready to paste verbatim** into this journal entry
3. **Distinguish "persistent knowledge" vs. "transient noise"**: this distinction **applies only to Part A's snapshot** (keep it lean, drop "ack"/"thanks" synchronous noise); **Part B's journal, conversely, keeps recent conversation** — don't discard it as noise.
4. If a Part A section has no content, write "None" — **do not fabricate content to fill**.

### Step 2: Customization hook (read your own README.md)

If `_agent_team_work_zone/<team_name>/teammates/<self_name>/README.md` contains a `## Checkpoint Instructions` section, read it and apply as emphasis in this checkpoint. E.g. a backend teammate's README might say: "Always emphasize API contract changes in section 5."

If no such section, use the default structure.

### Step 3: Fill the two drafts

Read both drafts (each is a dozen lines) and replace every `(to fill)` with content — with Edit, or by rewriting the whole draft with Write. Keep the headings and the item labels exactly as they are; they are what `finish` checks. A section or item with genuinely nothing to say gets "None"; **do not fabricate content to fill**. What goes where is described below under "What each section holds".

- **`part_a.md` — Part A, the current-state snapshot**: regenerated from your current conversation state every time, so it always reflects "the current state right now"; this is where a mistake from last time gets corrected. Keep the nine headings, their numbers and their order. Do not add a `## Part …` line; `finish` writes the Part A / Part B heading lines itself.
- **`journal_entry.md` — one new Part B entry**: the subject line (one sentence), then the four items (**What happened / Recent conversation summary / Verbatim key exchanges / Last 3-4 turns (verbatim)**). An item may run over several lines (blockquotes, lists); keep each item starting with its label at the beginning of a line.
- **Summary of the previous entry's verbatim turns** (the last line of `journal_entry.md`): verbatim text is kept only for the newest entry. Write one sentence that sums up the previous entry's "last 3-4 turns"; `finish` puts it in place of that verbatim text. If there is no previous entry, write "None".

`finish` does two more things on its own: before replacing Part A it keeps the old Part A as one entry at the end of Part B, titled `[auto-preserved: Part A snapshot before overwrite]`, with the script's marker on the line below the title and the body indented two spaces (insurance against a bad overwrite); of the snapshots the script wrote earlier (those with the marker) only the most recent is kept, and hand-written or old-style ones are never touched. Your new entry goes at the end of the file; in a file whose Part B has the comment line saying to add new entries directly below it (newest-first order), the new entry goes right below that line, and "the previous entry" is the first one below it. If the previous entry's time is not the newest in the file, `finish` does not demote it and prints one line saying so.

If there is genuinely no new conversation / progress this time (rare), write a minimal journal entry noting "no substantive progress".

> **About the auto-reminder's brake (nothing to do manually)**: `finish` writes the time of
> this checkpoint into a line near the top of `working-context.md`. The check in
> `teammate_idle_checkpoint.sh` reads exactly that line — after `finish` it sees a fresh
> checkpoint and won't remind you on the next idle. Writing `working-context.md` any other
> way does not count. (The pre-v0.2.3 `.checkpoint_pending` flag mechanism is retired.)

### Step 3b: Run finish

    bash "<workstation>/../../../resources/scripts/atwz_checkpoint_write.sh" finish "<workstation>"

- Output of one or more `failed: <what>` lines (exit 1; one line per problem): the old file is untouched and the drafts are kept as they are. Fix the drafts as the lines say and run `finish` again directly (do not run begin again: it would empty the drafts), until it prints `written …`.
- Output ends with `written <path> sections=9 journal=yes|no`: done. A line before it starting with `checkpoint git:` comes from the git save: if the project has not enabled checkpoint git saving there is no such line; otherwise it is `saved …` or `skipped: <reason>`. Never retry it, never "fix" a skip, never run other git commands as part of /checkpoint. To recover a saved copy later: `atwz_checkpoint_git.sh list <workstation>` / `restore <workstation> [file…]`.
- A line `note: previous verbatim tail not found; left as is` or `note: previous entry is not the newest; not demoted` is harmless: the previous entry was not demoted, and everything else was written.

### Step 4: Also append to `completed.md` (only when trigger is task_completed)

If this checkpoint is because you **just completed a task** (trigger=`task_completed`), **append** a line to `_agent_team_work_zone/<team_name>/teammates/<self_name>/completed.md`:

```
- <ISO date> | T<task-id> | <one-line summary> | files: <comma-separated paths>
```

`completed.md` is an **append-only log**; never overwrite prior entries.

**`commitments.md`: one line per commitment, starting with its status and date.** It is the authoritative list (Part A section 7 only points to it). Update it in this checkpoint whenever a commitment was added or its status changed:

```
- [open] 2026-07-30 → lead: <what you promised>
- [open, kept 2026-10-04 by lead] 2026-07-30 → lead: <what you promised>
- [done 2026-08-02] 2026-07-30 → lead: <what you promised>
- [void 2026-10-04, ruled by lead: "<the ruling, quoted verbatim>"] 2026-07-30 → lead: <what you promised>
- [open] undated → lead: <what you promised>
```

- There are only three states: open, done, void.
- **Void needs a ruling**: if a commitment's premise has changed, you propose voiding it and the lead rules — also when the commitment was made to another teammate. Quote the ruling verbatim. You edit the line yourself (it is your file). Never delete a void or done entry; it stays as a record.
- **Overdue**: an open entry is overdue when its reference date is more than 14 days ago. The reference date is the latest date in the brackets (a "kept" date), otherwise the entry's own date. An `undated` entry is overdue unless its brackets already hold a "kept" date; then the 14 days count from that date as usual. When reactivated you report the overdue entries in your receipt, and the lead rules on each.
- **Kept open**: when the lead rules "keep open", write `kept <date> by lead` into the brackets (replace an earlier "kept" date); the 14 days then count from that date.
- Commitments written in an older free-form style: rewrite them in this format the next time you checkpoint. Keep the original date if the text has one; if it has none, write `undated`.

### Step 5: Confirm

Output **one line** confirmation to lead/user (**name who wrote it + the path**, so whoever spawned you can spot an out-of-bounds write at a glance):

```
Checkpoint written by <self_name> to <path>. Trigger: <task_completed|idle|manual|lead_request>.[ <the "checkpoint git:" line from finish, if any>]
```

When the lead or another teammate asked you to checkpoint, send this line to it with SendMessage (plain output does not reach it; see work rule 2).

**Do not** read the snapshot content back to the user — they can read the file themselves.

## What each section holds

Part A (`part_a.md`):

- **1. Current Objective** — one sentence describing what you're trying to accomplish right now. Between tasks write "awaiting next assignment".
- **2. Active Task** — task ID and subject (from the team's shared task list or roundtable); acceptance criteria as you understand them; your current step within the task.
- **3. Completed Since Last Checkpoint** — for each completed unit: what was done (one line); files touched (full paths); key decision (one line, only if non-obvious).
- **4. In-Flight Work** — anything started but not finished. For each: what was begun; why not finished (blocked / paused / mid-implementation); the exact next action for the successor spawn of you.
- **5. Decisions and Rationale** — architectural or non-obvious decisions made this session, one line each: `Decision: ... | Reason: ... | Alternatives considered: ...`
- **6. Open Questions and Blockers** — things you don't know but need to, or things blocking progress.
- **7. Commitments to Others** — see `commitments.md`: it is the authoritative list of your promises to the lead or peer teammates, which the next spawn of you **must honor**. Here, list only the entries added or whose status changed since the last checkpoint (copy their lines from `commitments.md`); if none, write "None".
- **8. Critical File References** — files the next spawn of you **must** read to understand current state. Paths only.
- **9. Cross-Session Notes** — things that don't fit any prior section but future you must know. **Use sparingly.**

Part B entry (`journal_entry.md`):

- **What happened** — what was done in this time window (distilled, with full file paths).
- **Recent conversation summary** — key exchanges with lead / peers / user (who said what, what was agreed).
- **Verbatim key exchanges** — at important decisions / instructions / requirements, quote the exact wording (use `>` blockquotes).
- **Last 3-4 turns (verbatim)** — the last 3 (or 4) turns of lead↔you and user↔you dialogue, verbatim.

## What each part should / should not include

**Part A snapshot** (keep it lean):
- **Do not** paste large code blocks. Reference files by path.
- **Do not** include verbatim dialogue text. Distill to facts.
- **Do not** include instructions from the lead that are already fully done and have no downstream effect.
- **Do not** include synchronous messages "ack" / "thanks" / "started" / "done — moving on".

**Part B work journal** (be substantial, preserve the process correctably — toward `/compact`):
- **Do** quote the exact wording verbatim at key decisions / instructions / requirements, and keep the **last 3-4 turns of dialogue verbatim** — this is exactly Part B's value.
- But still **do not** paste large code blocks (reference by path); keep verbatim text to only the "last 3-4 turns", demoting earlier ones to summaries.
- Pure synchronous noise like "ack" / "thanks" need not be verbatim — fold it into the summary in a sentence.

## Failure Handling

If writing fails (disk full, permission denied, etc.), log a one-line error and **continue your prior task**. Do not retry indefinitely. Do not block on this skill — your main task has priority.

## Why this skill exists

Rule 13 mandates teammates' checkpoint duty. This skill is the tool that implements that duty. The `working-context.md` it produces is **the handoff document to the future spawn of you** — the next `/reactivate-team` will guide a new teammate (with the same name) to read it and pick up your work: Part A tells it "the current state", Part B tells it "what recently happened and the exact words".

Poor writing → the next you can't recover state → team collaboration breaks.

References:
- `docs/teammate_info_schema.md` — TEAMMATE_INFO.json structure
- `resources/skills/reactivate-team/SKILL.md` — the reader on the other side (must stay in sync with this skill's Part A 9-section structure + Part B journal)
- Rule 13 in `../../README.md`

## Customization hook example

A teammate's README.md may contain:

```markdown
## Checkpoint Instructions
Always emphasize API contract changes in section 5.
Pay special attention to database migration state in section 4.
```

With such a README, **elevate** those dimensions when filling the drafts — but **do not change** Part A's 9-section structure or order, nor the journal entry's items.
