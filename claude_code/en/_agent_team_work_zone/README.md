<!-- FRAMEWORK:START -->
# _agent_team_work_zone/ — Multi-Agent Collaboration Workspace (Team Edition)

> This directory is a multi-agent collaboration template **that supports Claude Code's built-in Agent Teams feature**. Each Claude Code conversation takes on a specific role; simple tasks use a flat workstation for solo work, while complex tasks use the **team lead + team office** organizational structure, leveraging Claude Code's built-in capabilities such as agent-team spawn to complete end-to-end collaboration.

> **This template is adapted for Claude Code 2.1.178** (session-level auto team, `TeamCreate`/`TeamDelete` removed, the `Agent` tool's `team_name` ignored) and requires **CC ≥ 2.1.178**. If your Claude Code is ≤ 2.1.177, use **[release v0.1.0](https://github.com/SR-A-W/agent-team-work-zone/releases/tag/v0.1.0)** instead (targets the old API).

## Environment Requirements

- **Claude Code** ≥ v2.1.178 (adapted for the 2.1.178 agent-teams API; older versions use release v0.1.0)
- **tmux** ≥ 3.2 (strongly recommended: split-pane display + survives SSH disconnects; not required — falls back to in-process if absent)
- **jq** (required: bootstrap uses it to add the framework's hooks to `.claude/settings.json`, and stops without it)

---

## Before you start

> [!IMPORTANT]
> **Keep `_agent_team_work_zone/` inside your project directory, and always start Claude Code in that directory** — the directory that *contains* `_agent_team_work_zone/`.
>
> A common mistake is to log in to an HPC cluster (or any server) and start `claude` in your home directory while the work zone sits in a project folder. Then:
> - Started in a directory **above** the project (for example your home directory): the settings and hooks in the project's `.claude/settings.json` are not loaded, including the switch that turns on agent teams; the project's skills are not available at startup either — they load only after Claude reads or edits a file inside the project.
> - Started in a **subdirectory** of the project: the skills and the project's CLAUDE.md are found, but the settings and hooks are still not loaded, so agent teams stay off; `/quickstart` stops and tells you to restart in the project root.
> - workstation (each agent's folder in the work zone) paths are resolved from the project root, so checkpoints and reactivation (`/reactivate-team`) look in the wrong place;
> - teammates start in the lead's current directory — if the lead runs in the wrong directory (or its shell has moved into a subdirectory), its teammates start there too and their relative paths fail.
>
> So: `cd /path/to/your/project`, then run `claude`. We strongly recommend a project-specific agent team work zone inside each project directory, with its own separate Claude Code session.
>
> **We strongly recommend not installing agent-team-work-zone in your home directory** (on Linux, macOS and Windows alike). When the project root is your home directory:
> - the project-level `.claude/` and the user-level `~/.claude/` are the same directory. The project settings the installer writes (the switch that turns on agent teams, and hooks on three events), its skills and its agent definitions all land in your user-level files and apply to every Claude Code session on the machine; in projects without the work zone those hooks cannot find their scripts and fail. Your personal skills and agents with the same name as the framework's (for example `checkpoint` or `reviewer`) are replaced by the framework's versions with no backup; your own hooks on those three events are replaced too (`settings.json` is backed up first).
> - the `CLAUDE.md` the installer writes in the project root becomes `~/CLAUDE.md`. Claude Code reads CLAUDE.md files from the start directory upward, so every project under your home directory reads it.
> - `_agent_team_work_zone/` sits at the top level of your home directory, so any Claude Code session started in your home directory (for example right after logging in to a server) treats the whole home directory as this project and loads the team settings.
> - tracking the work zone in git (see the next section) means a git repository rooted at your home directory; every file under home that is not in another repository falls inside it.
>
> If you need a team for no particular project, make a directory such as `~/my-team`, install there, and start Claude there.

### Track `_agent_team_work_zone/` in git (strongly recommended)

Commit `_agent_team_work_zone/` to your project's git repository together with your code, and don't add it to `.gitignore`. What git tracks is the agents' core working memory: role definitions, checkpoints, work journals, discussion notes and the team registry. Runtime-only temporary files are excluded by the work zone's own `.gitignore`.

- **The agents' working memory and logs are version-managed too.** Checkpoints, work journals, discussion notes and decisions are increasingly an important part of a project's development record. Tracking them in git — especially once pushed to GitHub — means the agents' project memory is managed by git: it is backed up, which greatly lowers the risk of losing it, and it can be rolled back, for example when the agents or the project have gone off track.
- **Easy migration to a new machine.** Clone the project on another machine, run `npx agent-team-work-zone config` there once from the project directory (installed from source: `bash _agent_team_work_zone/resources/scripts/bootstrap.sh --reconfigure`); it installs the skills and hooks, sets Claude Code up, and asks the install questions again, including the display mode and auto permission mode that are set per machine. Then start Claude in the project directory, and `/reactivate-team` brings back an agent team with the same roles and the same state.
- **Multi-developer collaboration.** Each developer can run one or more agent teams in the same project. The teams learn about each other through the work zone, and communicate or leave messages for each other via `git push` / `git pull` (for example through `meeting_room/`).

```bash
git add _agent_team_work_zone
git commit -m "Track the agent team work zone"
```

> [!CAUTION]
> Workstations can contain sensitive material (paths, hostnames, excerpts of data or conversations). For a public repository, review or scrub before pushing, or keep the work zone in a private repository.

---

## Initial Setup

### 1. One-click bootstrap

```bash
npx agent-team-work-zone init --lang en     # recommended (Node.js 18+); run from your project directory
# or, if you copied _agent_team_work_zone/ into the project yourself:
bash _agent_team_work_zone/install.sh
```

The script will:
- Check the Claude Code version
- Install `resources/skills/` and `resources/agents/` under `.claude/`
- Create or merge `.claude/settings.json` to enable the experimental agent teams feature
- Not delete the source directory (unlike the destructive behavior of the old install_skills.sh)
- On first install, check git: if the project is not in a git repository, or is inside one but not at its root, it tells you. At the root of a repository it asks whether to track `_agent_team_work_zone/` in git (default yes, recommended). Answering no adds `/_agent_team_work_zone/` to the project's `.gitignore`; delete that line later if you change your mind. Without a terminal it does not ask and changes nothing.
- In a terminal, it asks several questions with menus; pressing Enter all the way through takes the default for each, which includes writing auto permission mode into your global settings `~/.claude/settings.json` (this affects every project on this machine). If you do not want that, choose "skip" for that question.

### 2. Start Claude Code and build your first team

**Always start Claude Code in the project root** (the directory that directly contains `_agent_team_work_zone/`):

```bash
claude
```

The first time you start in this directory, Claude Code asks whether you trust this folder. The highlighted default is "No, exit", so pressing Enter all the way through exits Claude Code; choose "Yes, I trust this folder".

Then type `/quickstart`, optionally followed by a one-sentence task description:

```
/quickstart Add unit tests to this project
```

It asks you no questions: it looks at the project, chooses the team, builds it, and finally tells you who is on the team, how to use it, and proposes a small task that can be done in about 20 minutes; reply run or don't run, or just say what you want done. **Recommended for first-time use.**

**Once you are familiar: choose the roles and team yourself.** Start a named conversation for each role, and in it run the onboard skill (the agent will first ask whether you are recruiting a flat workstation or a team lead):

```bash
claude -n "Architect"
```

```
/onboard Responsible for project architecture design and experimental refactoring
```

### 3. Resume a conversation

```bash
claude --resume "Architect"
```

### 4. Sync state

After a long period of inactivity, run `/sync` in the conversation to scan workspace changes, restore identity if necessary, and check new messages.

### 5. Display mode (optional, user-level)

The display mode for team spawn must be configured in `~/.claude.json` or via a CLI flag (it cannot be fixed at the project level):

```json
{ "teammateMode": "auto" }
```

Or specify at launch: `claude --teammate-mode tmux`. See the official Claude Code documentation for details.

---

## Directory Structure

```
_agent_team_work_zone/
├── README.md                  ← the file you are reading (project charter)
├── meeting_room/              ← top-level meeting room: global communication across workstations / teams
│   ├── README.md
│   └── <Agent>_<type>_<YYYYMMDD>_<HHMM>_<description>.md
├── archive/                   ← top-level archive
├── <agent_name>/              ← flat workstation (no _team suffix)
│   ├── README.md              ← role definition
│   ├── notes.md / TODO.md / ACTIVE_JOBS.md / COMPLETED_JOBS.md
├── <agent_name>_team/         ← team workstation (ends with _team)
│   ├── README.md              ← team lead's role definition
│   ├── notes.md / TODO.md / ACTIVE_JOBS.md / COMPLETED_JOBS.md
│   ├── TEAMMATE_INFO.json     ← ★ team active-member registry (lead maintains; see docs/teammate_info_schema.md)
│   ├── roundtable/            ← intra-team communication (lead↔teammate within the team, tracker reports, etc.)
│   │   └── README.md
│   ├── archive/               ← intra-team archive
│   ├── team_recipes/          ← historical records produced by /spawn-team
│   └── teammates/             ← one subdirectory per teammate (persistent workstation; /reactivate-team restores from it on restart)
│       └── <teammate_name>/
│           ├── README.md              ← teammate's role definition (may contain ## Checkpoint Instructions section)
│           ├── working-context.md     ← Part A current-state snapshot (overwrite) + Part B work journal (append) (written by /checkpoint per rule 13)
│           ├── completed.md           ← append-only production log
│           ├── TODO.md                ← teammate's own to-do list
│           └── commitments.md         ← promises to lead / peer teammates
│
├── resources/                 ← all non-member resources
│   ├── README.md
│   ├── skills/                ← source of truth for skills (synced by bootstrap to .claude/skills/)
│   │   ├── quickstart/SKILL.md
│   │   ├── onboard/SKILL.md
│   │   ├── sync/SKILL.md
│   │   ├── check-inbox/SKILL.md
│   │   ├── archive-resolved/SKILL.md
│   │   ├── handoff/SKILL.md
│   │   ├── spawn-team/SKILL.md
│   │   ├── promote-to-team/SKILL.md
│   │   ├── evaluate-team/SKILL.md
│   │   ├── add-teammate/SKILL.md
│   │   ├── remove-teammate/SKILL.md
│   │   ├── bench-teammate/SKILL.md
│   │   └── remote-collab/SKILL.md
│   ├── agents/                ← source of truth for general-purpose subagents (synced by bootstrap to .claude/agents/)
│   │   ├── git-repo-manager.md
│   │   ├── tracker.md
│   │   ├── investigator.md
│   │   ├── reviewer.md
│   │   └── devil-advocate.md
│   ├── role_archetypes/       ← role archetype quick reference (not auto-loaded by Claude Code)
│   │   ├── README.md
│   │   ├── coding/   (bash-scripter / model-architect / dataset-specialist)
│   │   ├── config/   (training-config-author / eval-config-author)
│   │   ├── infra/    (env-configurator / container-builder)
│   │   └── analysis/ (data-analyzer / result-reporter)
│   ├── scripts/
│   │   ├── bootstrap.sh
│   │   └── install_skills.sh
│   └── hooks/                 ← reserved, to be enabled by terminal-form automation mode
│
└── docs/                      ← documentation
    ├── user_manual.md
    ├── agent-teams.md         ← new architecture design doc
    ├── teammate_info_schema.md
    └── upgrade_guide.md
```

### Workstation Naming Conventions

| Type | Convention | Example |
|---|---|---|
| Flat workstation | `<role_name>/` (**no** `_team` suffix) | `secretary/`, `git_keeper/` |
| Team workstation | `<role_name>_team/` (**ends with** `_team`) | `architect_team/`, `planner_team/` |
| Intra-team communication | `roundtable/` under the workstation | `architect_team/roundtable/` |
| Intra-team archive | `archive/` under the workstation | `architect_team/archive/` |
| Team audit | `team_recipes/` | `architect_team/team_recipes/` |
| Team-custom role (Tier 2) | `teammates/` | `architect_team/teammates/pytorch_patcher.md` |

**Key identification**: to determine whether a conversation is currently a flat workstation or a team lead, a skill only needs to check whether the workstation directory ends with `_team` and contains a `roundtable/` subdirectory.

---

<!-- FRAMEWORK:END -->

## Project Team Members

| Role Name | English Name | Workstation Directory | Mode | Brief Responsibilities |
|--------|--------|----------|------|----------|

> **After a new agent onboards, they must add their own information to this table**. The `Mode` column takes `flat` or `team`.

---

## New Agent Onboarding Guide

When the user assigns you a role in a new Claude Code conversation, follow these steps. (To build the first team in a project, the user is recommended to type `/quickstart` directly; see step 2 of "Initial Setup". The `/onboard` way below is for choosing roles yourself once familiar.)

### Recommended: use the `/onboard` skill

```
/onboard <task/role description>
```

The skill will first ask whether you are a **flat workstation** or a **team lead** (based on the nature of the task), then automatically complete:
- Role name extraction (decided autonomously by the agent)
- Workstation directory creation (based on the flat/team choice, create `<name>/` or `<name>_team/` and populate team-specific substructure)
- README, notes, TODO/ACTIVE_JOBS/COMPLETED_JOBS generation
- Member table registration

### Manual onboarding (for understanding the internal workflow)

1. Read this file (the project charter)
2. Decide whether you are a flat workstation or a team lead (flat / team)
3. Create the workstation directory:
   - Flat: `_agent_team_work_zone/<name>/`
   - Team: `_agent_team_work_zone/<name>_team/` plus the subdirectories `roundtable/`, `archive/`, `team_recipes/`, `teammates/`
4. Write README.md (including the full 13 work rules as a context-recovery anchor)
5. Write notes.md (working notes, organized by topic)
6. Write TODO.md / ACTIVE_JOBS.md / COMPLETED_JOBS.md
7. Register yourself in the project team member table above
8. Read `meeting_room/README.md` and (if you are a team lead) `<your workstation>/roundtable/README.md`

---

## Meeting Room and Roundtable

This project has **two levels** of communication spaces:

### Top-level `meeting_room/`

Global communication across workstations and teams. All flat workstations and team leads must scan this. Suitable for:
- Task handoff across teams
- Global announcements
- Communication between flat workstations

### `roundtable/` under each team workstation

Intra-team communication. **Only the corresponding team's lead and internal members** can see and modify it. Suitable for:
- Team lead dispatching tasks to teammates
- Collaboration between teammates
- Periodic status reports from the tracker
- Intra-team completion notifications

### Frontmatter Distinctions

**Top-level meeting_room** (unchanged):
```yaml
---
status: OPEN | IN_PROGRESS | RESOLVED
from: Architect              # agent English name, capitalized
to: Secretary                 # or ALL
date: 2026-04-11 15:30
priority: HIGH | MEDIUM | LOW
cc: [Planner, SkillSmith]    # optional, cc (read-only, no modification)
---
```

**Intra-team roundtable** (adds `kind` field; `from`/`to` use `<team>/<role>` lowercase with a slash):
```yaml
---
kind: TRACKER_REPORT | TASK | DONE | ERR | STATUS
status: OPEN | IN_PROGRESS | RESOLVED
from: architect_team/tracker  # lowercase, with team prefix
to: architect_team/lead
date: 2026-04-11 15:30
priority: HIGH | MEDIUM | LOW
---
```

See `meeting_room/README.md` and each team workstation's `roundtable/README.md` for details.

---

<!-- RULES:START -->
## Work Rules (13 items)

> **These rules are framework-maintained and refresh on upgrade.** Flat workstations and team leads carry the full rule set in their own workstation README (refreshed in place on upgrade); teammates carry a condensed subset instead (see `resources/teammate_rules.md`), written in by `/spawn-team` when the workstation is created. **Do not hand-edit this block — changes will be overwritten on the next upgrade; to customize, edit the user area outside the marker block.**

### 1. Low Coupling
Each agent only does what falls within its own responsibilities; no overstepping. **Specifically**:

- **Workstation ownership**: Each workstation directory (`<name>/` or `<name>_team/`) and everything inside it **belongs to its agent**. A workstation that isn't yours — **do not modify it**, including README, notes, TODO, roundtable, or any other file.
- **Team boundaries**: If you are not a team's lead or teammate, **do not write into that team's roundtable / archive / team_recipes / teammates**.
- **Promotion and migration**: Upgrading a flat workstation to a team lead **can only be invoked by that workstation itself** via `/promote-to-team`. A team lead **must not act on behalf of** another agent to do the promotion.
- **Helping out is not an excuse**: Even if you think another agent needs help, **send a TASK via meeting_room** and let them act themselves — do not modify their files directly.
- **Shared working tree and index**: all agents share one git checkout — the same working tree and the same staging area. Do not touch anything in the index you did not stage, and do not let it into your commit:
  - Check `git diff --cached --stat` before committing; always commit by explicit path: `git commit -m "…" -- <path>…`
  - Never `git add -A` / `git add .` / `git commit -a` (they sweep others' changes into your commit)
  - Never `git stash`, `git pull --rebase`, or a non-fast-forward merge (a stash hides other agents' uncommitted files; aborting or resetting a failed rebase or merge reverts them); pull with `git pull --ff-only`
  - Exception: the pull step of `/remote-collab` (run by its own script) may create a merge commit with `git merge --no-edit <remote>/<branch>` to merge in what another machine pushed; any conflict is backed out with `git merge --abort` and reported to the user, never resolved automatically, never stashed. Apart from this, still no non-fast-forward merges.
  - Never delete an existing `.git/index.lock` (another agent's git operation is in progress); if it persists and no git process is running, tell the lead — do not remove it yourself
  - For commits, merges and pulls in the shared checkout, prefer `cd "<project root>" && bash _agent_team_work_zone/resources/scripts/atwz_git_lock.sh run -- git …`, where `<project root>` is the absolute directory that contains `_agent_team_work_zone/` (your spawn prompt gives it); this works from any working directory, even when the project is a subdirectory of a larger repository
- **Cost of violating this rule**: The affected agent discovers on their next `/sync` that their workstation was modified without knowing by whom or why — this breaks continuity and trust.

### 2. Sufficient Information
Reports submitted to meeting_room / roundtable must be self-contained — readers should not need to conduct additional investigation to understand them.

### 3. No Duplicate Work
Before starting work, first check whether there is already relevant information in meeting_room (and in the roundtable of your team, if applicable).

### 4. File names must include the agent name and a precise timestamp
For all files submitted to meeting_room / roundtable, use the naming format:
```
<AgentEnglishName>_<type>_<YYYYMMDD>_<HHMM>_<brief description>.md
```
The timestamp must be precise to the minute (HHMM).

The `date` field in frontmatter must also include the time:
```yaml
date: 2026-04-11 15:30
```

### 5. Keep Meeting Room / Roundtable Clean
- `meeting_room/` and each `*_team/roundtable/` should only retain files in `OPEN` and `IN_PROGRESS` state
- After a task becomes `RESOLVED`, the agent handling the task moves the file to the corresponding level's `archive/` directory (top-level files → top-level archive, team files → team archive)
- `archive/` holds historical records — don't delete them, but they don't need daily attention

### 6. Role Persistence
Each agent's `README.md` is the anchor for role memory. After context compression, read it to restore role awareness.

### 7. The User is the Project Owner
Task assignment and priorities are decided by the user; agents do not directly assign tasks to each other (except that a team lead may assign tasks to teammates within their own team).

- **Record where a decision came from**: when you write a ruling or agreement into a file, state who proposed it and who approved it; quote "who decided" verbatim rather than paraphrasing. An agreement between teammates on a contract, interface, or field is a **proposal** until the lead rules — record it as "proposal (pending lead ruling)", never as "X ruled".
- **When a ruling changes a premise, say which work it cancels**: in the same message as the ruling, list the work that no longer needs doing and who is affected.
- **Write files only inside the project root**: the project root is the directory that contains `_agent_team_work_zone/` (`<absolute path of the project root>`). Every file you create or change goes under it; temporary files go at most to `/tmp` (or the temporary directory Claude Code gives you). To write outside the project, or to read a file outside the project that the user did not name, ask the user first and wait for consent. Output you don't want in git stays in the project and goes into `.gitignore`; do not move it out of the project.
  These do not count as going outside: files a framework skill says to read (for example `~/.claude/settings.json`); git writing the outer repository's `.git/` when the project is a subdirectory of a larger repository; caches tools write themselves (for example the pip or npm cache).

### 8. Meeting Room / Roundtable File Permissions
- **Archival authority belongs exclusively to the issuer (`from`)**: only the file's publisher (where `from` is you) may move a file to archive. All other agents have **no archival authority**, regardless of whether `to` points to them.
- Files whose `to` field **explicitly points to you**: you may modify their `status` (e.g. set to RESOLVED), but **you may not archive them** (archiving is done by the issuer).
- Files with `to: ALL` are status reports belonging to the publisher; other agents are read-only — do not modify or archive.
- Reports you submit yourself (`from` is you) can be managed by yourself (including archiving). Archive only after confirming all recipients have marked RESOLVED.
- **`cc` field**: if you are in `cc` (and not in `to`), the file is for your awareness only — **read-only, do not change status, do not archive**.
- **Intra-team roundtable** files follow the same permission logic, but `from`/`to` are parsed as `<team>/<role>`.
- **Team lead roundtable archival coordination**: the lead is the only role that scans its own roundtable (a teammate's `/check-inbox` does not scan roundtable), so for **completed-but-unarchived** roundtable docs — if the issuer is an active teammate, the lead **may immediately notify that issuer to archive it** (the archival action is still performed by the issuer; authority is unchanged); if the issuer has been disbanded, the lead **verifies the situation, then archives it itself or transfers the doc's ownership**.
- **Violating this rule may cause loss of other agents' work state**

### 9. Task Tracking (TODO.md / ACTIVE_JOBS.md / COMPLETED_JOBS.md)

Each agent maintains three task-tracking files **under their own workstation directory**:

- **`TODO.md`**: to-do items
- **`ACTIVE_JOBS.md`**: tasks currently running (SLURM jobs, scheduled tracker triggers, etc.)
- **`COMPLETED_JOBS.md`**: history of completed or canceled tasks

**⚠ These files MUST live in the workstation directory, NOT in `~/.claude/tasks/`**:

- ✅ Correct path: `_agent_team_work_zone/<your-workstation>/TODO.md` (on local disk, persistent, survives across sessions)
- ❌ Wrong path: `~/.claude/tasks/<session-id>/...` (Claude Code's **session-scoped** task list storage — **disappears the moment the current conversation ends**; any long-term TODO there will be permanently lost)

**Can I use Claude Code's built-in `TaskCreate` / `TaskList`?** Yes, but only for **in-session short-term tracking** (e.g., "a few steps I need to do in sequence within this conversation"). It is **not** a substitute for persistent TODO. Anything you need to remember across sessions **must** be written into the workstation's `TODO.md` / `ACTIVE_JOBS.md` / `COMPLETED_JOBS.md` — only markdown files in the workstation directory have persistent local-disk backing.

**Workflow**: TODO → start execution → ACTIVE_JOBS → complete/cancel → COMPLETED_JOBS

### 10. Accumulate Working Notes (notes.md)
Each agent maintains a `notes.md` file under their own workstation directory, recording **important knowledge that will be reused** accumulated through work:
- Understanding of the project directory structure
- Frequently used commands, paths, and file formats
- Pitfalls encountered and how they were resolved
- Experience summaries for specific workflows

**How to do it**:
- Append at any time, organized by topic (not a chronological stream)
- Keep it concise; record only knowledge that is truly reused
- In the "Context Recovery" section of your own README.md, guide yourself to read notes.md

### 11. Ask Questions Readily
For non-technical questions regarding the project's core requirements, purpose, and direction, **proactive questions are encouraged**. A wrong assumption costs far more than one extra question.

### 12. Team Leads Save Context Window
If you are a **team lead** (your workstation directory ends in `_team` and contains `roundtable/`), your context window is dedicated to **coordination** — forming teams, reading teammate summaries, reporting to the user, routing across teams. You do **not** do specific hands-on work such as coding/configuring/testing; that is delegated to teammates produced by `/spawn-team`.

When receiving a task that requires hands-on work, first judge:
- Can it be done in a few messages without burning context → handle it yourself
- Exceeds 1-2 files or requires parallel investigation → form a team
- One-off hands-on work: use a subagent (no `name`). An Agent call with `name` is a teammate in Claude Code (it has a pane, does not end when its task is done, is not in the registry, and is not restored after a restart); ATWZ calls it a temporary teammate. Use one only when you must message it while it works, name it `<slug>-tmp-<task>`, and `TaskStop` it as soon as its result is in. (ATWZ names three kinds of agent: a *registered teammate* has a workstation and a registry entry; a *temporary teammate* is an Agent call with `name` that has neither; a *subagent* is a call without `name`. Claude Code calls both of the first two 'teammates'.) When telling the user, keep the three apart; never call a named agent a subagent.

**Principle**: it's better to form a team early than to scramble after the context is exhausted.

**For flat workstations**: Rule 12 also reminds you — if you foresee that a task will become complex (requires multiple specialized skills, parallel workflows, adversarial investigation), **proactively suggest to the project owner to run `/promote-to-team`** to upgrade you to a team lead. Don't soldier on alone.

### 13. Teammate Workstation Self-Maintenance + Checkpoint Duty

**If you are a teammate** (workstation at `<team>/teammates/<your-name>/`):

- The 5 files in your workstation (`README.md` / `working-context.md` / `completed.md` / `TODO.md` / `commitments.md`) are **maintained only by you**. Lead reads but does not modify (rule #1).
- After each task completion, before going idle, when you receive a "run /checkpoint" reminder, or when the lead asks, you **must** invoke `/checkpoint` to update `working-context.md`.
- **Automatic reminder (works for in-process too, as of v0.2.3)**: when you've gone more than 15 minutes since your last save and try to go idle, the `TeammateIdle` hook blocks you with `exit 2` and feeds the "run /checkpoint first" reminder straight to you, forcing a save before idle. This path sidesteps the old chain's inability to identify in-process teammates, so it works in **both** in-process and tmux modes.
- ⚠️ But **do not treat the auto-reminder as your only safety net**: it catches you at most once every 15 minutes, so an unexpected exit can still lose up to ~15 minutes of work. Checkpointing remains your **proactive duty** — write one as soon as you finish meaningful progress, don't just wait to be blocked.
- `working-context.md` is your **handoff document to your future self (the next spawn of you)**. Poorly written → next-you cannot recover state.
- `commitments.md` records promises you made to others. Anything unfinished here must be picked up by next-you even if `/checkpoint` didn't capture it in working-context. If a commitment's premise has changed, ask the lead to rule it void instead of leaving it open; then mark it void in `commitments.md` yourself, quoting the ruling, and keep the entry.
- **Stay reachable**: teammates' messages reach you only after your turn ends. To watch a job, schedule a wake-up with `/loop`, then end your turn; do not wait inside the turn (a shell `until … sleep` loop, or a chain of checks) — neither a long blocking call nor a chain of short checks lets messages through; only ending the turn does. Ending the turn without a scheduled wake-up leaves the job unwatched; if you cannot use `/loop`, end the turn with a short status to the lead, who pings you to continue
- **On spawn / reactivation**: first write `teammates/<your-name>/.started` (the current time) before reading anything; end your receipt (`Resumed…` / `Ready`) with `Model: <name>, ID: <id>` quoted from your own system prompt, or `Model: not stated` if it gives none — don't guess
- **Read your workstation files to the end**: use the Read tool; if a notice says only part of a file was shown, keep reading from the offset it gives until you reach the end. `working-context.md` and `commitments.md` must be read to the end (in `working-context.md`, read Part A in full; its newest entries are at the end of the file, and older entries in between may be skimmed); if you could not finish one, name it in your receipt as `Unread: <file>`
- **Put problems in your report**: when you go idle the lead is notified automatically, and that notification may carry a summary of your turn, but the lead does not act on it. Everything the lead needs to know goes in your SendMessage report, including problems you ran into: a read that was cut short, a step that did not work, a file you did not finish reading

**If you are a team lead**:

- `TEAMMATE_INFO.json` (at the root of your workstation) is your **registry**. `/spawn-team` / `/add-teammate` / `/remove-teammate` / `/bench-teammate` / `/reactivate-team` update it automatically — **do not edit it by hand**.
- Every time you start a session (`claude --resume`), pay attention to the `SessionStart` hook's reminder — if there are teammates, **run `/reactivate-team` immediately** (no-arg; restores only active/idle — benched/temporarily-offline ones are skipped). Do not assume they came back on their own (**Claude Code does not automatically respawn teammates**).
- **When you suspect a teammate is dead, ping before concluding (the most common failure point)**: in practice it's almost never "the user mis-invoked `/reactivate-team`" — it's the **lead failing to confirm and assuming a teammate is still alive**. Any static signal — the `SessionStart` hook's text, `TEAMMATE_INFO`'s `status:active`, old inbox messages, `config.json` — is **evidence of neither life nor death**; **a receipt from several turns ago doesn't count either** (a receipt is point-in-time and expires — one teardown in between voids it). So **every** time you judge live/dead (**including the inverse "they're alive, no need to reactivate"**), **re-ping on the spot and never rely on an earlier receipt**: `SendMessage` returning an error saying no agent of that name is addressable or reachable (seen so far: `No agent named 'X' is currently addressable` and `No agent named 'X' is reachable.`; treat any future wording with that meaning the same way) **= definitively dead** (the fastest, hardest signal); succeeded-to-inbox but no reply = unknown. **Also: context compaction ≠ session restart** — compaction is same-process and teammates are usually still alive; don't be fooled by "Session restarted" (the hook branches on `source`, but still go by the ping).
- **When a teammate goes quiet — how to judge and what to do**:
  - **Messages can arrive hours late** (the teammate is in a long turn, waiting on a confirmation or permission prompt, …): no report ≠ no work. Before a deadline, go by reports and ping if you need to know; once the deadline has passed and a ping goes unanswered, you may inspect **landed state** (`git log`, finished artifacts) — **never its in-progress working files**
  - **A heartbeat summary of the form `[to X] …` is not a report to you**: it summarizes a message the teammate sent to X (observed in the lead's own idle notifications). Don't cite it, act on it, or record conclusions or inferred causes from it; if you need that information, ask the teammate for the original
  - **Never auto-respawn a silent teammate**: a ping that reaches the inbox but gets no reply = unknown state — possibly (a) waiting on a confirmation or permission prompt (in split-pane mode possibly a startup confirmation in its own pane; tool-permission prompts appear in your — the lead's — session and are easy to miss), (b) in a long turn (teammate messages wait until its turn ends), or (c) dead. Tell the user first, list these three possibilities, and act after the user confirms; don't assert which one it is without verifying. (A ping that returns an error saying no agent of that name can be found = definitively dead — see the previous bullet)
  - **When you yourself need to wait, use `/loop`**; not by waiting inside your own turn — while your turn runs, teammates' messages to you queue too
  - **After a spawn or reactivation, check two things**: the `teammates/<name>/.started` file the teammate writes first, and the `Model: <name>, ID: <id>` at the end of its receipt (usage in `/spawn-team`, `/reactivate-team`)
- **Send a working teammate one complete correction, not a stream**: a teammate receives nothing mid-turn — corrections you send one after another all arrive together when its turn ends, after it has already acted on the old instruction. Make a correction self-contained, say that it supersedes earlier ones, and wait for the receipt before sending the next
- **Temporary offline (benched) and on-demand wake**: Claude Code has no hard limit on the number of teammates. When a teammate is not needed in the current phase, use `/bench-teammate` to take it temporarily offline (full record + workstation retained, `status=benched`, **not** woken by no-arg `/reactivate-team` — saving the restore cost of at least about 70–80 thousand tokens per teammate after a restart, and it no longer gets idle-check reminders). Conversely, **at any point — especially when assigning work / before starting a task — the moment you judge you need a benched member's specialty, immediately propose waking it to the user**, and after the user consents (or names it directly) wake it via `/reactivate-team <name>`. The status table (active / idle / benched / offboarded) is yours to maintain and is **a black box to the user** — the user participates only at the "propose—consent" level, never touching status fields or picking from any list.
- **When the user is about to restart, upgrade or shut down, run `/prepare-restart` yourself**: when the user says they will restart, upgrade, shut down or close the session, or an update notice or upgrade output appears in your session, run it without waiting to be asked. It has every online teammate checkpoint and checks each file; only when all are confirmed do you tell the user it is safe to restart. Until then, never say "you can restart" or "no need to wait". Do not give the user the skill name; say "I'll have the teammates save their state first and tell you when it's done". The automatic reminder (`TeammateIdle` + exit 2) fires only when a teammate is itself about to go idle and is more than 15 minutes past its last checkpoint (a teammate that was just spawned or reactivated is not reminded during its first 15 minutes either); it is a backstop, not a guarantee.
- Do not modify any teammate's workstation files (rule #1). To make a teammate do something → `SendMessage`, never edit their files directly.

**Why this rule must exist**: Claude Code's agent-teams feature **does not persist teammate state across sessions**. When the lead restarts, all teammate sessions are gone — only the teammate's own `working-context.md` + the lead's `TEAMMATE_INFO.json` + `/reactivate-team` (the three pillars) can bring the team back.

**Cost of violating this rule**: teammate state is lost, lead hallucinates that teammates still exist, team collaboration completely collapses.

---
<!-- RULES:END -->

<!-- REFERENCE:START -->
## Pre-installed Skills

After installation, they can be triggered in a conversation via `/skill_name`. Some skills allow autonomous invocation by the agent (`disable-model-invocation: false`); others can only be triggered manually by the user.

### User-only manual trigger (`disable-model-invocation: true`)

| Skill | Command | Function |
|-------|------|------|
| quickstart | `/quickstart [task description]` | Recommended for first-time use: asks no questions; looks at the project, chooses the team, creates the lead workstation, spawns the teammates and waits until they are ready, then explains how to use the team and proposes a small task |
| onboard | `/onboard <description>` | New agent onboarding: first ask whether flat or team lead, then automatically complete naming, workstation creation, and member-table registration |
| sync | `/sync` | Sync workspace changes + role recovery after context compression |
| check-inbox | `/check-inbox` | Check the top-level meeting_room (for everyone) + the roundtable of the current team (for team leads), processed in chronological order |
| archive-resolved | `/archive-resolved` | Following rule #8, move RESOLVED meeting_room / roundtable files to the corresponding archive |
| handoff | `/handoff [--give\|--take]` | Task handoff: single skill with dual modes. The giver generates a handoff document (including why / progress / context); the receiver reads it and absorbs it into their own TODO. Treat the task as a black box |

### Agent-autonomous invocation (`disable-model-invocation: false`)

| Skill | Command | Invoked by | Function |
|-------|------|--------|------|
| promote-to-team | `/promote-to-team` | flat agent autonomously | Upgrade a flat workstation to a team lead: rename the directory, populate team substructure, add rule 12 and lead-specific sections to the README |
| spawn-team | `/spawn-team` | team lead autonomously / any agent (if flat, will first trigger promote) | 6-phase structured team formation: task decomposition, lineup proposal, plan-mode gating, adversarial check, user confirmation, emit spawn prompt + save recipe |
| evaluate-team | `/evaluate-team` | team lead autonomously | Analyze current team efficiency: which teammates are busy, idle, missing roles, redundant |
| add-teammate | `/add-teammate` | team lead autonomously | Add a teammate to an existing team |
| remove-teammate | `/remove-teammate` | team lead autonomously | Retire a teammate: graceful handoff + archive their output |
| bench-teammate | `/bench-teammate <name>` | team lead autonomously | Temporarily take a teammate offline (benched): final checkpoint + close session, not woken by no-arg `/reactivate-team` after a restart, keep full record; wake later with `/reactivate-team <name>` |
| remote-collab | `/remote-collab start\|pull\|push\|stop\|status` | team lead (or a flat workstation) when the user asks | Work with a team on another machine through the same git remote: a Haiku watcher checks the remote on a schedule and tells the lead only about documents for this team; the lead merges and pushes; any conflict is backed out and reported to the user |
| broadcast-rule | `/broadcast-rule` | team lead autonomously (after the user agrees to the rule change) | Send a rule change to every live teammate, record it in the team's standing `RULES_LEDGER.md` and track acknowledgements; teammates who are offline pick it up when they are reactivated |
| prepare-restart | `/prepare-restart` | team lead, by itself (you do not type it) | When you say you are about to restart, upgrade or shut down, the lead first has the online teammates checkpoint and checks that each file landed; it tells you it is safe to restart only when all are confirmed |

**Important**: `/evaluate-team`, `/add-teammate`, `/remove-teammate`, `/bench-teammate`, `/broadcast-rule`, and `/prepare-restart` are only valid in **team-lead context**. If mistakenly invoked from a flat workstation, the skill will immediately alert and refuse to execute.

### Claude Code built-in skills (use directly)

| Skill | Command | Purpose |
|-------|------|------|
| schedule | `/schedule ...` | Create scheduled remote agents (cron triggers); commonly used by team leads to launch a tracker |
| loop | `/loop <interval> <prompt>` | Repeatedly run a prompt at intervals within the current session (timed wake-ups while monitoring, so the agent stays reachable between checks — see rule 13) |

---

## General-purpose Custom Subagents

Located in `.claude/agents/` (synced by bootstrap from `resources/agents/`). These are **project-wide general-purpose** subagents that every workstation can reference via the `Agent` tool or team spawn mechanism.

| Subagent | Model | Responsibilities |
|----------|------|------|
| git-repo-manager | sonnet | Git repository management: branches, merge conflicts, history review, cleanup, tags |
| tracker | haiku | Read task status on a cron schedule and write snapshot reports. **Default intervals: training 12h / eval 4h**. Launched by the team lead via `/schedule` |
| investigator | **opus** (alias, auto-tracks latest flagship) | **Deep hypothesis-driven investigation for "the run completed but results look abnormal" cases** (not for runtime error debugging). Read-only. Uses the flagship model because deep reasoning is required |
| reviewer | sonnet | Review diffs/files against a checklist with tiered output (blocker/suggestion/nit). Read-only |
| devil-advocate | **opus** (alias, auto-tracks latest flagship) | Adversarial challenge on a plan: find counterexamples, question assumptions, enumerate failure paths. Fresh each time (no accumulated memory). Uses the flagship model because the strongest critical thinking is required |

---

## Role Archetype Quick Reference

Located under `resources/role_archetypes/`. These are **templates referenced by team leads during `/spawn-team`** — **not auto-loaded by Claude Code**, **not subagent definitions**. Their granularity sits between "general-purpose subagent" and "project-specific teammate", helping a team lead quickly draft a spawn prompt.

See `resources/role_archetypes/README.md` for details.

---

## Storage Layers for Team-Created Role Definitions (Three Tiers)

When a team lead uses role archetypes to form a team, the concrete teammate definitions produced have three storage options:

| Tier | Location | When to use | Naming |
|---|---|---|---|
| **1 (default)** | inline in the spawn prompt + `<team>/team_recipes/<timestamp>_<slug>.md` audit | one-shot task, no cross-task reuse | no prefix |
| **2 (occasional)** | `<team>/teammates/<role>.md` | same custom role reused multiple times within the team | no prefix (directory isolation) |
| **3 (rare)** | `.claude/agents/<team>_<role>.md` | want Claude Code to auto-load and be globally referenceable | **team prefix is required** to avoid cross-team conflicts |

The default path is Tier 1 — this keeps `.claude/agents/` always clean, containing only the 5 globally-general subagents. Tier 3 is only used in rare cross-team referencing scenarios.

---

## Troubleshooting

- **Claude Code version too old**: `bootstrap.sh` will error out. Upgrade to ≥ v2.1.178, then run `bash _agent_team_work_zone/resources/scripts/bootstrap.sh` from the project directory (`npx agent-team-work-zone init` will not run again, because `_agent_team_work_zone/` is already there); or use [release v0.1.0](https://github.com/SR-A-W/agent-team-work-zone/releases/tag/v0.1.0)
- **A skill is missing under `.claude/skills/`**: from the project directory, rerun `bash _agent_team_work_zone/resources/scripts/bootstrap.sh`; confirm that the source file exists at `resources/skills/<name>/SKILL.md`
- **Skill modifications don't take effect**: Claude Code loads skills when a session starts. Restart the session or refresh via the `/agents` command
- **Never edit `.claude/skills/` or `.claude/agents/` directly**: these are runtime derived copies and will be overwritten by the next bootstrap. **The source is in `resources/`; edit only the source**
<!-- REFERENCE:END -->
