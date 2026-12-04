# Changelog — agent-team-work-zone (English Team Edition)

All notable changes are recorded in this file. Format follows [Keep a Changelog](https://keepachangelog.com/); versioning follows semantic versioning `vMAJOR.MINOR.PATCH`.

---

## v1.4.0 (2026-12-04)

MINOR (backward compatible): **the installer no longer installs into your home directory (add `--allow-home` to do it anyway), the lead starts the pre-restart check by itself, three kinds of agent are told apart, a large working-context.md has its old journal entries archived, and upgrades copy first and then swap**.

### Added
- **Install and upgrade refuse the home directory.** When the project folder is your home directory, `install.sh`, `upgrade.sh`, `bootstrap.sh` and `npx agent-team-work-zone init` / `upgrade` / `config` say why in bold red (the project's `.claude/` is then your user-level `~/.claude/`: the framework's settings, hooks and skills apply to every Claude Code session on the machine, and personal skills and agents with the same names are overwritten with no backup), then stop without changing anything; the same with or without a terminal, and they do not wait for input. To install or upgrade there anyway, re-run with `--allow-home`, or set `ATWZ_ALLOW_HOME=1` first; then no warning is shown. `ATWZ_ASSUME_YES` / `--yes` do not get past it. On an upgrade the check comes before any migration, so an upgrade from an older version stops first too.
- **Old journal entries move out of a large working-context.md automatically.** Over 80 KB, checkpoint moves the oldest journal entries verbatim to working-context.archive.md in the same folder, normally bringing the file down to about 40 KB; the 3 newest entries and the latest snapshot are always kept, so a file can stay larger. Nothing is deleted: the moved entries are in the archive; in projects with git saving turned on, the archive is saved too. A file that is already large has many entries moved at once, at the first script-written checkpoint after the upgrade; workstations still written by hand are not affected. A respawned teammate does not need to read the archive.
- **Three kinds of agent are now told apart: registered teammates, temporary teammates and subagents.** In Claude Code an Agent call with a name creates a teammate (with a pane, and it does not end when done). The docs now separate registered teammates (workstation and registry entry) from temporary ones (not in the registry): a temporary teammate is named <slug>-tmp-<task>, is stopped as soon as its result is in, and is not restored after a restart; /prepare-restart lists any still running before a restart. Teammates leave out the name when sending an agent to help.

### Changed
- **/prepare-restart is now run by the lead itself.** When you say you are about to restart, upgrade or shut down, or an update notice or upgrade output appears, the lead first has the teammates save their state and tells you it is safe to restart only when all are confirmed; you no longer type the skill name. The update notice, the "Next steps" after an upgrade and the migration output now say the same: before restarting, tell the lead you are about to restart and wait until it says you can.
- **"Team size limit" is now called "suggested team size".** The number of teammates suggested for your subscription has always been a suggestion (going over it asks you to confirm, never refuses); the skills and docs now name it that way, including the user manual's subscription-tier paragraph, which now says "suggested team size (only a suggestion)", matching the table on the same page. The cost of waking one teammate at a restart now reads "at least about 70–80 thousand tokens".
- User manual and README: no longer say using the home directory as the project is fine; they now strongly recommend not installing agent-team-work-zone in the home directory (on Linux, macOS and Windows alike) and say why: the project's `.claude/` is then the user-level `~/.claude/`, so the framework's settings, hooks and skills apply to every Claude Code session on the machine, and personal skills and agents with the same names as the framework's are replaced with no backup; its `CLAUDE.md` is read by every project under home; tracking it in git means a repository rooted at home. For a team with no particular project, make a directory such as `~/my-team` and install there. The user manual also states that the installer refuses a home-directory target and how --allow-home / ATWZ_ALLOW_HOME=1 overrides it.
- **Upgrades copy first, then swap.** An upgrade now copies the new `resources/` and `docs/` beside the old ones and renames them into place; if it fails partway, the old copy is still there, and the error says where it is. Temp copies left by an earlier attempt are removed at the next upgrade. `_agent_team_work_zone/.gitignore` gets four rules for these temp copies.
- **The shared scripts are sturdier.** The upward search for the project root in the three hooks now stops for every path form (before, with no `CLAUDE_PROJECT_DIR` and a relative cwd, a hook kept running until its time-out); `/remote-collab` reads the front matter of meeting-room documents with CRLF line endings. New: `resources/scripts/atwz_platform.sh`, and a `.gitattributes` in the work zone (.sh/.md/.json/.conf fixed to LF line endings in git). Otherwise no change in behaviour on Linux and macOS.

### Fixed
- **Both texts of the "teammate is gone" SendMessage error are now recognised.** Besides "is currently addressable", Claude Code also reports "is reachable."; every skill treats any error meaning "no agent of that name" as "the teammate is gone".
- **A subagent no longer writes a checkpoint into its parent teammate's workstation.** /checkpoint runs only when you hold a spawn prompt from /spawn-team, /add-teammate, /reactivate-team or /quickstart; teammates tell their subagents not to run /checkpoint.
- **/promote-to-team stops when the rename fails.** If renaming the workstation directory to the team directory fails (for example because a file in it is open, or a process has its working directory inside it), it shows you the exact error and does not go on with the later steps; close whatever is using the directory and run it again.
- **revived_count means one thing everywhere.** A respawn adds 1 only when the workstation already holds a real checkpoint; /add-teammate and /quickstart count the same way. /add-teammate no longer overwrites the files of a workstation that already exists.

### Migration (v1.3.1 → v1.4.0)
- The upgrade copies the new `install.sh` and `upgrade.sh` (the two at the root of the work zone), so the home-directory check and `--allow-home` reach existing installs. If your install is in your home directory, this upgrade stops before changing anything: with the new `upgrade.sh` or npm, add `--allow-home`; an older `upgrade.sh` does not pass arguments on, so use `ATWZ_ALLOW_HOME=1 bash _agent_team_work_zone/upgrade.sh` instead.
- `_agent_team_work_zone/.gitattributes` is created when the install has none; a `.gitattributes` of your own is never overwritten: the upgrade lists the framework's rules and you decide whether to add them.
- `_agent_team_work_zone/.gitignore` gets four rules appended: `/.resources.old.*/`, `/.resources.new.*/`, `/.docs.old.*/`, `/.docs.new.*/` (none added twice; no .gitignore is created when there is none).
- The work rules changed (item 12 added to the teammate rules excerpt and item 2 reworded; the lead rule now has the lead run the pre-restart check by itself), so the rules block in every workstation README is replaced as a whole and the old block is backed up next to each README.
- A working-context.md already over 80 KB has many old journal entries moved to working-context.archive.md at once, at the first script-written checkpoint after the upgrade; workstations still written by hand are not affected.
- After upgrading, restart: before restarting, tell the lead you are about to restart and wait until it says you can; after restarting, run `/reactivate-team` for each running team.

---

## v1.3.1 (2026-11-18)

PATCH (backward compatible): **`/checkpoint` gets its structure and timestamp from a script, a new `/prepare-restart` skill checks every teammate's checkpoint before a restart, a new work rule says to write files only inside the project root, the `/remote-collab` watcher no longer goes through `/loop`, and the 3–5 team size is now a recommendation, not a limit**.

### Added
- **`/checkpoint` gets its structure and timestamp from a script.** New script `resources/scripts/atwz_checkpoint_write.sh` with three subcommands: `begin` creates two small drafts in the workstation (the nine Part A headings and the items of this journal entry, all written out in advance); the teammate fills only the drafts and no longer has to read the whole old file; `finish` checks that the nine sections are all there, every item has content and no placeholder is left, and only then assembles the new `working-context.md` (the `_Last updated:` time is written by the script), replaces the old file atomically, and then does the git save; when the check fails, the old file stays as it was, the drafts are kept, every problem is printed on its own line, and the teammate runs finish again after fixing them. The old Part A is kept as one indented "auto-preserved" entry at the end of Part B, carrying the script's marker; only the most recent marked one is kept, and hand-written or old-style snapshots are never touched. The previous journal entry's verbatim turns are replaced by the one-sentence summary the teammate writes (both "3-4" and "3–4" spellings are recognised; nothing is demoted when the previous entry's time is not the newest in the file). A file whose Part B has the comment line saying to add new entries directly below it is treated as newest-first, and the new entry goes right below that line. Entry boundaries are only dated entry headings. `verify` only checks and never writes; it prints `ok last=<time>`, `incomplete: <what is missing>` or `missing`. The script works under bash 3.2 and is the same in zh and en.
- **New skill `/prepare-restart` (check before a restart).** Before a restart, an upgrade or closing the session, the lead has every online teammate checkpoint, checks each file with `verify`, and tells you it is safe to restart only when all are confirmed; if someone is still not confirmed after 10 minutes, it tells you who and what the situation is, and you choose to wait a little longer or restart now. You can type `/prepare-restart` yourself, and the lead calls it when you say you are about to restart, upgrade or shut down.
- **The `/remote-collab` watcher creates its scheduled task directly.** No more `/loop`: the new script `resources/scripts/atwz_cron_expr.sh` works out the cron expression for an interval (avoiding :00 and :30), the new `atwz_remote_collab.sh` subcommand `cron-expr` takes the interval from the configuration and calls it, and the watcher copies the result into CronCreate as it is. The check prompt does not start with `/` and does not contain `/loop`; the first check after a respawn is no longer counted as 2 rounds. The interval is limited to 1–59 minutes or 1, 2, 3, 4, 6, 8, 12 hours, at most 12 hours, so 12 checks take at most 6 days and the scheduled task never reaches the 7-day automatic expiry. The watch-and-alert mode of `resources/agents/tracker.md` likewise creates its scheduled task directly and deletes it by the recorded ID.

### Changed
- **The idle check hook `teammate_idle_checkpoint.sh`** now goes by the time `finish` writes at the top of `working-context.md`, not by the file's modification time: a file that was merely written (by hand, half-finished, wrong structure) no longer counts as a checkpoint. During the transition the modification time is still used: while `_agent_team_work_zone/resources/scripts/` has no `atwz_checkpoint_write.sh` yet, or while the file is in the old format without that line (in that case the reminder adds "next time, write it with the begin/finish steps of /checkpoint"). The `/remote-collab` watcher (name ending in `-remotewatch`) still goes by modification time: its check script appends a line to the file every round, and that is its checkpoint.
- **`/reactivate-team`**: before spawning, the lead runs `verify` for each teammate; "last checkpoint" in the list is the file's `_Last updated:` value, and incomplete or missing files are marked. In the spawn prompt, when the file is missing, has no `_Last updated:`, lacks some of the nine sections or has no Part B, the teammate does not invent content: it sends its receipt as usual, ending the line with ` Checkpoint incomplete: <what is missing>`, and the lead handles it; the report lists it on its own line.
- **New work rule: write files only inside the project root.** Every file created or changed goes under the project root (the directory that contains `_agent_team_work_zone/`); temporary files go at most to `/tmp` or the temporary directory Claude Code gives this session; writing outside the project, or reading a file outside it that the user did not name, needs the user's consent first. Output you don't want in git stays in the project and goes into `.gitignore`. Files a framework skill says to read, git writing the outer repository's `.git/`, and tool caches do not count. It sits under work rule 7; the teammate rules excerpt gets item 11 (teammates ask the lead); the spawn prompts and teammate README template of `/spawn-team` and `/add-teammate` get a "Boundary" line, and the default scope in `/quickstart` gets one sentence.
- **The `/checkpoint` confirmation line**: when the lead or another teammate asked for the checkpoint, the line is sent to it with SendMessage (plain output does not reach it). The request texts of `/prepare-restart` and `/bench-teammate` also say to reply with SendMessage.
- **Work rule 13**: before a restart, an upgrade or a shutdown, the lead runs `/prepare-restart` first, and does not tell the user it is safe to restart until all confirmations are in.
- **Teammate sessions are ended with TaskStop.** `/bench-teammate`, `/onboard` (switching a teammate's model), `/quickstart` (a respawn that came back with a suffixed name) and `/remote-collab` (the team-renaming steps) no longer send a structured shutdown request: the Claude Code documentation has no such message, and without the exact form of the reply, some teammates do not send the structured reply and never shut down. Only when TaskStop reports an error do they fall back to the structured request, with the exact form of the reply in the message. After a teammate is stopped, send nothing to its name: that restarts it with its whole earlier conversation (tested on Claude Code 2.1.316). So `/remote-collab start` looks at the registry before checking whether the watcher is present, and a `benched` watcher is spawned again without a message first.
- **`/remote-collab check` counts per batch and stays quiet when nothing concerns this team.** `commits=<n>` and the changed-file counts are now since the last check, and no longer keep growing while nothing is merged locally. When a batch has no documents for this team, no status change of our documents, no changes outside the excluded directories (meeting room, archive, the two team directories) and no team-name warning, the output is only `no updates`: the watcher sends nothing and the background script does not wake the lead; the work record and `remote_seen` say `no updates (<n> commits, nothing for us)`, which `status` shows.
- **The scope of `/remote-collab` push approval is stated**: the approval covers only pushes this team starts; when several teams share one working directory, a push by any of them sends every team's commits that are not pushed yet. To keep them apart, give each team its own clone or git worktree (the cost: teams on the same machine then also exchange meeting-room documents only through commits and merges).
- **The digest directory of `/remote-collab` background-script mode** is renamed to `<team dir>/remote_collab_digests/`; watcher mode still uses `digests/` in the watcher's workstation. Digests already written to the old directory are not moved; they do no harm there.
- **`_agent_team_work_zone/.gitignore`**: the digest rules are narrowed to the watcher workstation's `digests/` and the new `remote_collab_digests/`, so other `digests/` directories of your own are no longer ignored; the temp files an interrupted script write leaves behind (`*.tmp.<process id>`, listed one by one) are added; so are the `/checkpoint` draft directory `.checkpoint_draft/` and the temp file used when replacing the file.
- The minimal checkpoint (Part A only) of the watcher and of the watch-and-alert mode now uses `atwz_checkpoint_write.sh begin … --no-journal`, then `finish`.
- The 3–5 team size is now a recommendation, not a limit. Claude Code has no hard limit on the number of teammates (see the official agent teams documentation); when a team goes over 5, the lead tells the user once that coordination cost and usage will rise, then goes ahead, without refusing or requiring anyone to be taken offline first. Changed in /spawn-team, /add-teammate, /onboard, and the lead rules and skills table in the README. /bench-teammate is updated to match: it no longer says benching "frees an online slot", and instead states the two things benching actually saves: after a restart, no-arg /reactivate-team does not wake the teammate (about 70–80 thousand tokens of restore cost per teammate), and it no longer gets idle-check reminders.

### Migration (v1.3.0 → v1.3.1)
- The upgrade causes no extra reminders because a `working-context.md` is in the old format: without the time the script records, the idle check still goes by the file's modification time, and the reminder only adds "use begin/finish next time".
- New skill `/prepare-restart`: from now on, before restarting a session or upgrading, first tell the lead "prepare to restart" or type `/prepare-restart`, and close the session only after it says you can restart.
- The new `/checkpoint` never removes earlier hand-written or old-style "auto-preserved" snapshots; it cleans up only the marked snapshots it wrote itself.
- `.gitignore` drops the old lines `*/digests/`, `*_team/digests/` and `*_team/teammates/*/digests/`: if you have a `digests/` directory of your own that stayed out of git because of the old rules, it now shows up in `git status`, and you decide whether to commit it.
- The work rules changed (one item added under rule 7, item 11 added to the teammate rules excerpt, and rule 13's paragraph on benching reworded so that it no longer says the number of online teammates is capped), so the rules block in every workstation README is replaced as a whole and the old block is backed up next to each README. The idle check hook changed, and the upgrade installs the hooks again. After upgrading, restart your sessions and run `/reactivate-team` for each running team.

---

## v1.3.0 (2026-10-28)

MINOR (backward compatible): **teammate models follow your subscription, and a new `/remote-collab` skill lets two teams on two machines work on one repository through git and the meeting room**.

### Added
- **Teammate models follow your subscription.** `/quickstart` and `/onboard` detect your plan (Pro, Max 5x, Max 20x, Team / Enterprise, API key, or unknown) with the new `resources/scripts/atwz_detect_tier.sh`, and write the result to `<team>/model_policy.json`: the default teammate model (Pro haiku; Max 5x sonnet; Max 20x opus; Team / Enterprise, API key and unknown sonnet) and a teammate limit (Pro 2, Max 5x 4, Team / Enterprise 4, otherwise 5). `/spawn-team` and `/add-teammate` take their defaults from it; a model you name in the conversation always wins, and a reactivated teammate keeps the model in the registry. Teammates are never given `fable` by default, because Fable can be billed per use and a teammate's session would then stop at a consent prompt. A skill cannot change the lead's own model or effort, so the closing message adds one sentence of advice when the lead's current setting differs from the suggestion (for example "type /effort medium" on Pro). `/quickstart` uses the defaults without asking; `/onboard` offers a default, a more economical and a custom choice. The file is described in `docs/model_policy_schema.md`. A teammate's effort follows the lead: the `effort` setting of the Agent tool has no effect on teammates (tested in both display modes), so it can only be changed through the lead's own effort, with `/effort` or `claude --effort`.
- **`/remote-collab`**: two developers whose Claude teams run on different machines work on the same repository through git and the meeting room. Five subcommands: `start`, `pull`, `push`, `stop`, `status`. `start` checks the setup first (git-tracked work zone, a remote and upstream branch, different team names on the two sides, the same framework `VERSION`), then asks you two things in one message: how to check the other side's updates, and how pushing should work (a push sends the whole branch, code included; list the commits before each push and wait for your approval, the default, or let the lead push whenever needed). There are two ways of checking, both fetch only and never touch your working tree: (1) by default, a haiku watcher, `<slug>-remotewatch`, checks every 30 minutes; (2) a background script checks every 50 minutes by default, with no resident teammate and no usage while there are no updates; when there are updates the script exits and wakes the lead, and a one-off haiku subagent writes the digest; a single-person workstation can use this way without upgrading. When the other side sent documents for this team, a digest file is written (who to assign them to and how urgent they are are only suggestions; the lead decides) and the message to the lead is at most 5 lines; when they pushed only code, it is one line. Neither the watcher nor the subagent merges or assigns work. The watcher's check rules are in their own file, `resources/skills/remote-collab/watcher_rules.md`; each check is a single run of the script: the new `check` option `--journal` writes one work-record line to its working-context.md (replacing the previous one, so the file does not grow), and `--loop-job` counts its checks, printing `respawn_due` at `--respawn-after` (12 checks by default, about 6 hours at 30 minutes), or already at half of it in a check that brings documents; the watcher then asks the lead to spawn it again, and the lead runs `/bench-teammate` (with the watcher name from the configuration) and `/remote-collab start`, without asking you (`/bench-teammate` no longer asks you either when `/remote-collab` calls it), so the watcher's context mostly stays below 100,000 tokens (above that, the Haiku price per token is 5 times higher). Background-script mode uses the new `watch` and `watch-stop` subcommands. When teammates are shown in process and Claude Code is recent enough, `start` also asks whether to set `subagentPromptCacheTtl: "1h"` in this machine's `.claude/settings.local.json` (in-process teammates get only a 5-minute prompt cache by default and miss it on every check). After a session restart, `/reactivate-team` resumes the scheduled checks automatically when it restores the team (in either way). Only the lead merges and pushes: a merge that cannot fast-forward creates a merge commit, any conflict is aborted and reported to you, and nothing is stashed. In watcher mode, even when nothing changed, the lead wakes once per check, because every turn of the watcher ends with an idle notification to the lead that cannot be turned off; the lead does nothing on it, but the turn still costs, and these idle notices also stay in the lead's context, so left on for long they make the lead's context compaction come sooner (measured: one idle notice together with the lead's reply is about 300–350 tokens, about 110,000 tokens a week at the default 30 minutes; estimated: with an Opus lead, about $1–1.5 a day at API list prices. The default is 30 minutes because the scheduled loop uses cron, which fires evenly only for minute counts that divide 60, and 30 minutes is within the 1-hour prompt cache). Background-script mode has none of these idle costs. Not yet tested between two real machines, nor under macOS bash 3.2 (the same applies to `atwz_detect_tier.sh`).

### Changed
- **`/check-inbox`** also accepts `<team folder>/<member>` (for example `alice_team/lead`) in `from`, `to` and `cc` of meeting-room documents, as it already did in a team's roundtable.
- **Teammate rule 10** gains one exception: the `/remote-collab` pull step may create a merge commit with `git merge --no-edit`; on any conflict it runs `git merge --abort` and reports to the user. Everything else still avoids non-fast-forward merges.
- **`meeting_room/README.md`**: a new section for a team on another machine using the same repository: names written as `<team folder>/<member>`, the two team names must differ, and only one side edits a document at a time (the sender does not edit it after sending and archives it only after the other side's RESOLVED has been pulled in).
- **`resources/agents/tracker.md`**: the alert mode now says it is verified that each `/loop` wake-up returns to the teammate itself, and mentions the `/remote-collab` watcher as one use of that mode.
- **Closing messages of `/quickstart` and `/onboard`** now state the teammate model chosen for your plan, how to change it with one sentence ("switch <member> to sonnet"), and, when it applies, the advice for the lead's own model and effort. `/quickstart` drops the line "how to assign the next piece of work", which repeated the paragraph above it.

### Migration (v1.2.1 → v1.3.0)
- `npx agent-team-work-zone@latest upgrade`, or `bash _agent_team_work_zone/upgrade.sh`. No user data is migrated. The new `/remote-collab` skill is installed into `.claude/skills/` with the other skills. Existing teams have no `model_policy.json`, so their teammates stay on sonnet; to use the defaults for your plan, have the lead detect your plan and write this file (the "Choose the teammate model" step of `/onboard`). Work rule 10 changed (the `/remote-collab` exception), so the rules blocks in workstation READMEs are replaced and each old block is backed up next to its README (`README.md.rules.bak.<time>` / `README.md.teammate_rules.bak.<time>`). The upgrade also refreshes `meeting_room/README.md` and appends the missing new patterns to `_agent_team_work_zone/.gitignore`: the model policy's temporary file and the `/remote-collab` runtime files (state, last-seen records, digests, the watcher's loop job, the background script's pid file, temporary files), which change on every check; your own lines are not changed. Restart your Claude Code sessions afterwards and run `/reactivate-team` for each running team, so that they load the new and changed skills and teammates use the new rules.

---

## v1.2.1 (2026-10-24)

PATCH (backward compatible): **the `/quickstart` closing message explains how split-pane members join Remote Control**.

### Fixed
- The `/quickstart` closing message now tells you how each split-pane member joins Remote Control (type `/remote-control <member name>` in its pane) instead of saying it had not been verified.

### Migration (v1.2.0 → v1.2.1)
- `npx agent-team-work-zone@latest upgrade`, or `bash _agent_team_work_zone/upgrade.sh`. No user data is migrated and the work rules did not change, so no `.bak` files are created. Restart your Claude Code sessions afterwards so that they load the updated `/quickstart`.

---

## v1.2.0 (2026-10-24)

MINOR (backward compatible): **a new `/quickstart` skill that builds a first team in one command, a short name `config` for `reconfigure`, a starter list of rejected words in the plain-vocabulary section, clearer rules for reading workstation files and keeping commitments, and installer fixes**.

### Added
- **`config`**: `npx agent-team-work-zone config [project-dir]` (or `atwz config`) is a short name for `reconfigure` and does the same thing. `reconfigure` still works. The source-install option `bootstrap.sh --reconfigure` is unchanged. The `help` text, the npm README, the user manual, the upgrade guide, the template README and the installer's hints now show `config`. If you see `Unknown command: config`, your `atwz` or the version cached by npx is older: upgrade it (`npm i -g agent-team-work-zone@latest`), run `npx agent-team-work-zone@latest config`, or keep using `reconfigure`.
- **`/quickstart`**: the recommended start for first-time users. Start Claude Code in the project root and type `/quickstart`, optionally followed by one sentence describing a task. It asks nothing: it reads the project, picks a team of at least two members (on the sonnet model by default) and builds it.
- **The `/quickstart` closing message** opens with a short summary of the project and what you seem to want, then lists the members and what each does, how to work with them, and a proposed first task that runs only if you say so. Before describing Remote Control it checks how you are logged in: Remote Control needs a claude.ai account, and with any other login the message says so in one sentence.
- **An interrupted `/quickstart` picks up where it stopped** when you type it again, also in the same session. It never overwrites an existing team; there it points you to `/reactivate-team` or `/onboard`.
- **Quick modes in `/onboard` and `/spawn-team`**, used only by `/quickstart`: they skip the step-by-step confirmations and take the answers `/quickstart` passes in. In this mode `/spawn-team` allows a team of two.
- **The optional "Plain vocabulary" `CLAUDE.md` section ships with a starter list of rejected words**: coined phrases banned outright, and ordinary words banned only in one stated use, each with what to write instead. A project that already has this section keeps its list unchanged on upgrade and on `config`; copy the new entries from `_agent_team_work_zone/resources/claude_md_optional/plain_vocabulary.md` by hand.

### Changed
- **Members read their workstation files to the end** when spawned, reactivated or added: after a partial read they continue from the offset given, and a file they could not finish is reported in the receipt as `Unread: <file>`; the lead has it finished before assigning work. Spawn prompts now give the lead's address (`team-lead`), and a new member no longer reports its small skeleton files as unread.
- **Commitments have three states: open, done and void.** A teammate proposes voiding and the lead rules on it; the entry is kept. Open entries older than 14 days, undated ones and old free-form ones are counted in the reactivation receipt, and `/evaluate-team` lists overdue commitments.
- **Teammate rules**: the idle notification may carry a summary of the turn, but the lead does not act on it, so everything the lead needs, problems included, goes in the SendMessage report. The 15-minute pause in checkpoint reminders after a spawn or reactivation is now written down.
- **`meeting_room/README.md`**: conventions for a team that works from another repository.
- **Docs (README and user manual)**: recommend `/quickstart` to first-time users and `/onboard` to those who want to choose the role and team themselves; start Claude Code in the project root, not above it or in a subdirectory; in the first-start dialog choose "Yes, I trust this folder" (the highlighted default, "No, exit", quits); pressing Enter through an install in a terminal turns on auto permission mode in your global settings; the npm command is written as `config`.
- **Installer hints**: after a first install, the installer's "Next steps" and the npm `init` message say to start Claude Code in the project root, choose "Yes, I trust this folder" the first time, and type `/quickstart`; `/onboard` is for experienced users who want to choose the roles themselves. Upgrades and `config` keep the previous text.

### Fixed
- **`/spawn-team` can now run Bash.** Writing the team registry (jq) and recording the spawn time (date) need it, so without it a session not in auto mode got extra permission prompts.
- The installer's display-mode text said "Shift+Down" switches teammates. In in-process mode you select a teammate in the list below the input box with the up/down arrow keys and press Enter; the text now says so.
- On a first install, `.claude/settings.json` was created with mode 600, so others sharing the project could not read it. It now gets the normal mode (644 under the default umask).

### Migration (v1.1.0 → v1.2.0)
- `npx agent-team-work-zone@latest upgrade`, or `bash _agent_team_work_zone/upgrade.sh`. No user data is migrated. The new `/quickstart` skill is installed into `.claude/skills/` with the other skills. The work rules changed, so the rules blocks in workstation READMEs are refreshed and each old block is backed up next to its README (`README.md.rules.bak.<time>` / `README.md.teammate_rules.bak.<time>`). The upgrade also refreshes `meeting_room/README.md` and the top-level `upgrade.sh`. It does not touch your `CLAUDE.md`, so the new starter list of rejected words is not added to a section you already have. Restart your Claude Code sessions afterwards and run `/reactivate-team` for each running team, so that teammates use the new rules and skills.

---

## v1.1.0 (2026-10-04)

MINOR (backward compatible): **a `reconfigure` command, arrow-key menus for every question, clearer warnings, and recommended `CLAUDE.md` sections added by default**.

### Added
- **`reconfigure`**: `npx agent-team-work-zone reconfigure [project-dir]` (or `atwz reconfigure`; source install: `bash _agent_team_work_zone/resources/scripts/bootstrap.sh --reconfigure`). It re-runs the setup on an existing install: re-syncs the framework skills, agents and hooks, merges `.claude/settings.json` (backing it up first if you had your own hooks on `SessionStart`, `TeammateIdle` or `SessionEnd`), adds any missing framework sections to `CLAUDE.md`, and asks again every install-time question (the two optional sections, git tracking, display mode, auto permission mode; as on a first install, the auto permission menu defaults to Enable, so pressing Enter through `reconfigure` turns it on). It is not a reinstall and not an upgrade: it uses the version already installed, and it does not change anything inside `_agent_team_work_zone/`. It needs an install of v1.1.0 or later; upgrade an older install first.

### Changed
- **Every question during install and upgrade is an arrow-key menu** (↑/↓ to move, Enter to confirm, number keys to pick): the language, the optional sections, git tracking, and the source installer's question about an existing `.claude/`. Defaults are unchanged except for the optional sections (below). Without a terminal nothing is asked and defaults apply, as before.
- **The two optional `CLAUDE.md` sections** ("Messages to the user (format)" and "Plain vocabulary") are now strongly recommended and **added by default on a first install**, also when there is no terminal (the installer then prints how to remove them: delete the section marked `<!-- ATWZ-OPTIONAL:<id> -->`). **An upgrade never adds them and never asks**, so after upgrading, your agents keep writing to you as before; to add them, run `reconfigure` in a terminal. `reconfigure` without a terminal leaves them alone. They are only ever appended; existing `CLAUDE.md` content is never changed or removed.
- **Upgrades no longer ask about display mode and auto permission mode.** These are asked on a first install and by `reconfigure` only; an upgrade keeps your current settings and tells you how to change them. (Before, pressing Enter through an upgrade could turn auto permission mode on.)
- **Warnings stand out**: lines starting with ⚠ are bold orange-red, and options marked as recommended are green. Colours appear only in a terminal and never when `NO_COLOR` is set; logs and pipes get plain text.
- **npm `upgrade`**: if it cannot tell whether the install is the Chinese or the English edition, it shows a language menu (without a terminal it still asks for `--lang`).

### Fixed
- v1.0.0 described a separate npm package named `atwz` so that `npx atwz …` would work. npm does not accept that name, so that package does not exist. The `atwz` command itself is unchanged: install the main package once with `npm i -g agent-team-work-zone`, then use `atwz <command>`; for one-off use, run `npx agent-team-work-zone <command>`. The npm README, the `help` text and the guides are corrected.

### Migration (v1.0.0 → v1.1.0)
- `npx agent-team-work-zone@latest upgrade`, or `bash _agent_team_work_zone/upgrade.sh`. No user data is migrated and the work rules did not change, so no `.bak` files are created. The upgrade does not add the optional `CLAUDE.md` sections and does not touch your display-mode or permission settings; run `reconfigure` afterwards if you want to change any install-time choice.

---

## v1.0.0 (2026-10-04)

MAJOR (no breaking change): **install and upgrade with npm**. How your agent teams work is unchanged; this release adds a new way to install and upgrade the framework, a notice when a newer version is out, and a git check on first install. The major version marks the new distribution channel. `bash _agent_team_work_zone/upgrade.sh` keeps working as before.

### Added
- **npm package** `agent-team-work-zone` (Node.js 18 or later, plus bash and jq; native Windows is not supported):
  - `npx agent-team-work-zone init [project-dir] [--lang zh|en]` sets up `_agent_team_work_zone/` in a project (the current directory if none is given) and runs the installer. If the project already has a `.claude/` directory, it merges into it: framework skills and agents are added or updated by name, your own are kept, and `.claude/settings.json` is merged (the framework's `SessionStart`, `TeammateIdle` and `SessionEnd` hooks replace any you had for those three events; if you had any, your original file is first saved as `.claude/settings.json.bak.<timestamp>` and the installer prints its path). It refuses if the work zone already exists. Without `--lang` it asks when run in a terminal, and uses English otherwise.
  - `npx agent-team-work-zone upgrade [project-dir] [--yes]` upgrades an existing install from the package itself, with no download. It detects the installed language.
  - `--version` and `help`.
  - Install it once with `npm i -g agent-team-work-zone` to get the short command `atwz` (`atwz init`, `atwz upgrade`). A small package named `atwz` also exists so that `npx atwz …` works; install only one of the two globally. *(Corrected in v1.1.0: npm did not accept that package name, so it does not exist.)*
- **New-version notice**: when Claude Code starts, a hook compares your version with the latest published one and, if yours is older, prints the upgrade commands (npm and source) and the reminder to restart sessions afterwards. It looks up the latest version at most once a day, in the background (once a newer version is found, every session start shows the notice until you upgrade), and stays silent on any failure, so it never slows down or blocks a session. Turn it off with `ATWZ_UPDATE_CHECK=0` or by creating `_agent_team_work_zone/.no_update_check`.
- **Git check on first install**: if the project is not in a git repository, or the work zone is not at the repository root, the installer warns. At the repository root it asks whether to track `_agent_team_work_zone/` in git (strongly recommended; default yes). Answering no adds `/_agent_team_work_zone/` to the project's `.gitignore`. Without a terminal it does not ask and leaves tracking on. Upgrades never ask.
- `UPGRADE_SOURCE_DIR=<dir> bash _agent_team_work_zone/upgrade.sh` upgrades from a local copy of the framework instead of downloading it.

### Changed
- **Major-version upgrades** now print what the new major version changes, what the upgrade overwrites (framework files; the framework-maintained rules blocks in READMEs are refreshed, with backup; `.claude/settings.json` is merged again) and what it leaves alone (what you wrote in your workstations and `meeting_room/`, registries, `settings.conf` and other data), and suggest committing `_agent_team_work_zone/` to git first; the upgrade itself makes no backup. Confirm in a terminal, or with `--yes` (`ATWZ_ASSUME_YES=1`) when there is no terminal. Without either it cancels with exit code 3 and says how to confirm (it used to print only "Upgrade cancelled" and exit 0).
- At the end of an upgrade: restart your Claude Code sessions and run `/reactivate-team` for running teams — sessions and teammates that were already running may still use the old skills.
- Source install (`install.sh`) in a project that already has a `.claude/` directory: the question now says what actually happens (a merge, as described above for `init`); declining, or running without a terminal, exits with code 3 and prints the command to finish the install (`bash _agent_team_work_zone/resources/scripts/bootstrap.sh`). It used to exit 0. Its closing message now gives both upgrade commands (npm and source).
- The upgrade now also replaces the top-level `_agent_team_work_zone/upgrade.sh` with the new version (safely, while the old one is running).
- The optional "Messages to the user (format)" `CLAUDE.md` section now asks for the heading to be a level-1 Markdown heading (`# To Be Read By User`) followed by a bold status line, so it stands out. Optional sections are only ever appended, so if you added this section earlier, your `CLAUDE.md` keeps the old wording: update it by hand from `resources/claude_md_optional/user_message_format.md`.
- `docs/upgrade_guide.md`: new sections on npm, upgrading from a local directory, major-version upgrades, the new-version notice, and what to do after an upgrade.

### Fixed
- Running the installer no longer changes the file mode of an existing `.claude/settings.json` (it used to become `600`). Hook commands now quote the project path, so they also work when the path contains spaces. An upgrade cancelled at the confirmation step, or one that finds you are already up to date, no longer leaves a copy of the new framework in `_agent_team_work_zone/.upgrade/`.

### Known issues
- If your `CLAUDE.md` contains the framework sections under headings in the other language (or under renamed headings), running the installer again, or upgrading, appends a second copy of those sections (running the installer again also repeats the first-install questions; an upgrade does not ask). Nothing existing is changed or removed; delete the duplicate by hand. A fix is planned.
- A skill or agent of your own that has the same name as a framework one is replaced by the framework's, without a backup. Rename yours (or back it up) before installing.
- Hooks you add again to `SessionStart`, `TeammateIdle` or `SessionEnd` are replaced again at the next install or upgrade (a new `settings.json.bak.<timestamp>` is made each time). Hooks on other events are kept.
- `jq` is required by the installer and the upgrade (to write and merge `.claude/settings.json`); without it they stop with exit code 1. The installer's own `jq` check still calls it optional, which is wrong.
- Installing both `agent-team-work-zone` and `atwz` globally fails because both provide the `atwz` command; install only one. *(No longer applies: see v1.1.0.)*
- The new scripts were checked for macOS by reading the code; they have not yet been run on a Mac.

### Migration (v0.5.0 → v1.0.0)
- **With npm**: `npx agent-team-work-zone@latest upgrade` (add `--yes` when there is no terminal). **From source**: `bash _agent_team_work_zone/upgrade.sh`.
- This is a major version, so the upgrade asks you to confirm and shows what it overwrites. No user data is migrated, and the work rules did not change, so no `.rules.bak` files are created.
- After upgrading, restart your Claude Code sessions and run `/reactivate-team` for running teams.

---

## v0.5.0 (2026-10-04)

MINOR (backward compatible): **teammates you can tell apart from "never started" and keep reachable, rules for a shared working tree, optional checkpoint saving in git with a git lock, a skill for broadcasting rule changes, optional CLAUDE.md sections, and upgrades that leave your own files alone**.

Requirement: the optional git lock needs git 2.5 or later. Everything else works without it.

### Changed
- TeammateIdle checkpoint hook: the age gate now measures from the later of the `working-context.md` mtime and `.started`, so a just-reactivated teammate is no longer nudged at its first idle. The reminder text still reports the time since the last save. With no `.started` present, behaviour is unchanged.
- Rules self-heal in the spawn/reactivate prompts: before replacing an old full rules section in a teammate README, the teammate copies it to `README.md.teammate_rules.bak.<UTC timestamp>` and reports the backup in its receipt; the lead mentions it to the user.
- Spawn, add and reactivate prompts use absolute `<project_root>` paths. A teammate's working directory is not necessarily the project root, and `CLAUDE_PROJECT_DIR` is not set in its Bash.
- `CLAUDE.md.template` (new installs only): the "read teammate signals from reports" principle now covers messages that arrive hours late and `[to X]` heartbeat summaries, allows inspecting landed state (`git log`, finished artifacts) after a missed deadline plus an unanswered ping, and forbids telling the user an unverified cause for a teammate's silence.
- `/checkpoint` has a new last step that runs the git save when the project has turned it on; the confirmation line carries its result. Confirmation is now Step 6.
- `/spawn-team`, `/add-teammate` and `/reactivate-team` prompts tell the teammate to read the team's `RULES_LEDGER.md`, record any rule it has not recorded yet, and acknowledge it in its receipt. The lead fills the ledger from those receipts.
- README skills table: the `loop` row now describes timed wake-ups while monitoring (see rule 13), and a new `/broadcast-rule` row; the team-lead-only note includes it.
- Template `.gitignore` also ignores teammate start markers, hook logs, the idle hook's counter, the registry backup, and temp files that an interrupted write can leave behind. Rules backups stay tracked, because they can hold user content.
- `bootstrap.sh` prints a warning when git is older than 2.5 (needed only by the optional git lock), and a one-line notice when git is not installed.

### Added
- Spawn and reactivation prompts start with a step 0: the teammate writes `teammates/<name>/.started` (current UTC time) before reading anything, so the lead can tell "never started" from "busy".
- Ready / Resumed receipts end with `Model: <name>, ID: <id>`, quoted from the teammate's own system prompt (or `Model: not stated`). The lead records the ID in the registry as the new optional field `model_resolved` and flags any mismatch with the requested model or the teammate README, editing neither. `schema_version` stays 2; registries without the field keep working.
- No-receipt procedure in `/spawn-team`, `/add-teammate` and `/reactivate-team`: after about 10 minutes without a receipt, the lead reads the teammate's tmux pane (best effort), checks `.started` against the spawn time, and tells the user the possible causes. It never respawns automatically.
- Tracker agent: a new watch-and-alert mode (Mode B). A low-cost Haiku teammate waits on one outcome via `/loop`, stays idle between checks, messages the lead only on a result, an anomaly or when it stops, and requires an explicit `stop_when`.
- Work rules (README rules block):
  - rule 1: shared working tree and index discipline — commit by explicit path; no `git add -A` / `commit -a` / `stash` / `pull --rebase` / non-fast-forward merge; use `pull --ff-only`; never delete an existing `.git/index.lock` (tell the lead if it persists); and the git lock for commits, merges and pulls in a shared checkout;
  - rule 7: decision provenance (who proposed, who approved, quoted verbatim; an agreement between peers is only a proposal until the lead rules), and a ruling says which work it cancels;
  - rule 13, teammate side: stay reachable (to watch a job, schedule a wake-up with `/loop` and end the turn — teammate messages arrive only when a turn ends), plus the `.started` and model-ID receipt duties;
  - rule 13, lead side: when a teammate goes quiet (messages can arrive hours late; after a missed deadline plus an unanswered ping, inspect only landed state; `[to X]` heartbeat summaries are not reports; never respawn automatically — list the possible causes to the user; wait with `/loop`; check `.started` and the model ID after a spawn), and send a working teammate one complete correction rather than several pieces.
- Teammate rules (`teammate_rules.md`, carried into every teammate README): a notice that the block is maintained by the framework and replaced on upgrade, with the old block backed up as `README.md.teammate_rules.bak.<timestamp>`; new items 8 (stay reachable via `/loop`), 9 (decision provenance) and 10 (shared working tree and index, and the git lock).
- A new "Before you start" section in the README, and the same guidance in the user manual's Quick Start: keep `_agent_team_work_zone/` inside your project directory and always start Claude Code in that directory (starting `claude` in your home directory on an HPC login node is the common mistake; using the home directory itself as the project still works); and tracking `_agent_team_work_zone/` in git is strongly recommended (backup and rollback of your agents' project memory, bringing the team up on another machine, coordinating several developers' teams through `git push` / `git pull`), with a caution about sensitive material in public repositories.
- User manual: a "Known Limitations" section — teammate messages are delivered only at turn end; subagents cannot run `/loop` (observed for Explore); one memory failure can take down the whole team (one memory-limited job, or in-process mode); resources of the same OS account are invisible to the framework, so never kill processes by name; no convention for using `meeting_room/` across repositories; one git worktree per teammate is not supported.
- Checkpoint saving in git (optional, off by default). Turn it on per project with `bash _agent_team_work_zone/resources/scripts/atwz_checkpoint_git.sh enable`. Each `/checkpoint` then also saves the teammate's workstation files in git, so a checkpoint survives a `git stash`, a bad merge or an accidental overwrite.
  - `snapshot` mode (the default) stores the files under a private reference `refs/atwz/checkpoints/<team>/<name>`; your branch, `HEAD`, `git status` and the shared staging area are untouched, and nothing shows up in your commits.
  - `commit` mode commits the workstation's files on the current branch in a commit that contains only those files (deletions included); anything else that is staged stays staged; commit hooks run as usual.
  - The setting lives in `_agent_team_work_zone/settings.conf` (`checkpoint_git = off | snapshot | commit`); commit it so other machines share it. Commands: `enable` / `disable` / `status`; `enable` tells you at once whether it will have any effect here.
  - Each save re-checks whether it can save and reports one `saved …` or `skipped: …` line in the checkpoint confirmation. A checkpoint never fails because of git.
  - `list` and `restore` bring back a saved copy; a current file that differs is first kept as `<file>.before-restore.<UTC time>`.
  - Snapshots stay on your machine: the framework never pushes them, a normal `git push` sends only branches, and a fresh clone does not fetch them.
- Git lock for a shared checkout: `cd <project root> && bash _agent_team_work_zone/resources/scripts/atwz_git_lock.sh run -- git …` runs one git command at a time across all agents. It waits while another git operation is running (it never deletes `.git/index.lock`), waits at most 3 minutes, then gives up with exit code 75. A lock on the same machine that is over 10 minutes old and whose process has exited is cleared. Commit mode uses the lock automatically.
- `/broadcast-rule` (team lead): sends a rule change to every live teammate in one complete message. Each teammate records it in a "## Team rule changes" section of its own README and replies `ACK` followed by the rule's id (for example `ACK R-20261004-1`). The lead keeps a standing `RULES_LEDGER.md` next to `TEAMMATE_INFO.json`; teammates that are offline or not yet spawned read the ledger when they are spawned or reactivated and acknowledge in their receipt.
- Optional `CLAUDE.md` sections in `resources/claude_md_optional/`: "Messages to the user (format)" (messages triggered by a teammate's report start with **Team brief**; messages the user should read start with **To Be Read By User** and a status line: Decision needed / Progress / Correction / Quiet round) and "Plain vocabulary" (plain words, no coined names, few abbreviations, and an inline list of words the user has rejected). On a first install, `bootstrap.sh` asks about each section (`[y/N]`, default No; skipped when there is no terminal). On y it appends the section once — it is skipped if its `<!-- ATWZ-OPTIONAL:<id> -->` marker is already in `CLAUDE.md`. Install and upgrade never modify or delete existing `CLAUDE.md` content; they only append — the framework sections if missing, and optional sections only when you answer y.

### Fixed
- Registry writes in `/spawn-team`, `/add-teammate`, `/reactivate-team`, `/bench-teammate` and `/remove-teammate`: the temp file is now created with `mktemp` next to the registry (it was a shared `/tmp/info.json`, which two writers could overwrite and which was not moved atomically when `/tmp` is on another filesystem); it is seeded with `cp -p`, so the registry keeps its file mode; and it is removed on failure.
- `/add-teammate`: a missing registry is initialized per schema v2 (the text said v1).
- `/add-teammate` gives the new teammate's README the teammate rules block, with its markers, when it creates it, as `/spawn-team` already did — so later upgrades can refresh it.
- `/reactivate-team` Step 4: the jq example now defines `info=…`; it was used undefined, and with `mktemp` it would have created the temp file in the current directory.

### Known issues
- The two new scripts were checked for macOS (bash 3.2 and BSD tools) by reading the code only; nothing has been run on a Mac yet.
- The git lock only coordinates commands run through it; a plain `git` command run without it is not held back. A lock left by another machine is never cleared automatically: remove it by hand after a crash there (until then, waiters give up with exit code 75). A stale lock on the same machine is cleared only after 10 minutes.
- Checkpoint snapshots are local to the machine (not pushed, not cloned), so they do not help on a new machine; tracking `_agent_team_work_zone/` in git does. `restore` cannot recreate a workstation directory that was deleted entirely. `git push --mirror`, or an explicit push of `refs/*`, would send the snapshots.
- `.before-restore.*` copies stay in the workstation until you delete them.

### Migration (v0.4.0 → v0.5.0)
- **Required**: `bash _agent_team_work_zone/upgrade.sh`. It overwrites the framework files (`resources/`, `docs/`, `CHANGELOG.md`), refreshes the top-level README framework / rules / reference blocks, refreshes the rules block of every lead/flat workstation README that has one and the `TEAMMATE_RULES` block of every teammate README that already has one (both with backup), appends the new `.gitignore` patterns, writes VERSION, and re-runs `bootstrap.sh` (which installs the new `/broadcast-rule` skill). A teammate README without the block is left alone and gets it on its next spawn or reactivation; text above the block is never changed.
- **Expect backups**: the rules text and the teammate rules text both changed in this release, so every README whose block is refreshed gets one backup next to it — `README.md.rules.bak.<timestamp>` (top-level README and lead/flat workstations) or `README.md.teammate_rules.bak.<timestamp>` (teammates). They are not cleaned up automatically.
- **`.gitignore`**: in `_agent_team_work_zone/.gitignore`, only these patterns are appended, and only the ones that are missing, under one comment line: `*_team/teammates/*/.started`, `.hook_logs/`, `*_team/teammates/*/.checkpoint_nudge_count`, `*_team/TEAMMATE_INFO.json.bak`, `*_team/.info.??????`, `**/.README.md.??????`, `/.VERSION.??????`, `/settings.conf.??????`. Your own lines are not rewritten, reordered or removed. If the install has no `.gitignore`, none is created; the upgrade prints where the template's version is and what it would ignore.
- **Not touched**: the upgrade never creates, changes or deletes `_agent_team_work_zone/settings.conf`, any `<team>_team/RULES_LEDGER.md` or any `TEAMMATE_INFO.json`, and never modifies existing `CLAUDE.md` content (the framework sections are appended only if they are missing). No user-data migration: a registry without `model_resolved` keeps working.
- **Optional CLAUDE.md sections are not offered during an upgrade.** To add one: `printf '\n' >> CLAUDE.md && cat _agent_team_work_zone/resources/claude_md_optional/<file>.md >> CLAUDE.md` (files: `user_message_format.md`, `plain_vocabulary.md`).
- **git**: the optional git lock needs git 2.5 or later; `bootstrap.sh` warns if yours is older. Checkpoint saving in git stays off until you run `atwz_checkpoint_git.sh enable`.

---

## v0.4.0 (2026-10-04)

MINOR (backward compatible): **checkpoint safety — teammates no longer write the shared registry, registry writes are validated, subagents are kept out of checkpoint loops — plus upgrade refreshes that no longer silently lose your content**.

### Changed
- Teammates no longer write `TEAMMATE_INFO.json`: `/checkpoint` drops its registry-update step, so the registry is written only by the lead. This removes the lost-update race when several teammates checkpointed at once.
- Registry `schema_version` 1 → 2: the `last_checkpoint_at` field is removed. A teammate's last checkpoint time now comes from its `working-context.md` file mtime in `/reactivate-team`, `/evaluate-team` and `/sync`. Old registries that still carry the field keep working; it is ignored. `/onboard` and `/promote-to-team` create new registries with `schema_version: 2`, and `/spawn-team` initializes per schema v2.
- `/reactivate-team` shows "Last checkpoint" as how long ago `working-context.md` was modified, with the file's `_Last updated:` line as the readable time. The receipt line reads "Resumed from checkpoint at <time>. Ready."
- `/checkpoint` confirmation names the writer: "Checkpoint written by <name> to <path>. Trigger: …".
- SessionStart hook: when a detected team is not the current agent's own workstation, the reminder now says to stay silent about it, both after a restart and after a context compaction. Previously it said "briefly mention it to the user".
- Teammate rule 2 (resend): a successful SendMessage means delivered, and silence is not loss. Resend only if SendMessage errored or the recipient says it did not arrive. Address the lead by its registered name, copied verbatim.
- Rules refresh on upgrade: where an existing README had no RULES markers yet, the rules block used to run up to the next `## ` heading, so notes written after the rules were moved into `.rules.bak`. The block now ends at the last line that matches the framework rules, extended to the end of the last numbered `### N.` rule, and stops at the first separator: `---`/`***`/`___`, an un-numbered `##`/`###` heading, or `<!--`. Lines taken into the block, or left outside it, are counted with a ⚠ warning. A same-named heading with no framework text under it (your own rules section) is skipped. To keep notes outside the managed block, separate them from the rules with `---` or an un-numbered heading.

### Added
- `/checkpoint` identity check (fail closed): a teammate confirms the workstation is its own, using its spawn prompt plus a `README.md` naming it, before writing. A subagent that only received a reminder naming someone else's workstation refuses and reports back.
- `/checkpoint` preserves the previous Part A snapshot as a Part B entry before overwriting Part A, so a bad overwrite can be recovered.
- `/reactivate-team` checks that `TEAMMATE_INFO.json` parses before spawning anyone (`jq empty`, or a PowerShell equivalent). On failure it spawns no teammate and gives restore commands: from `TEAMMATE_INFO.json.bak`, else from git.
- Registry writes in `/spawn-team`, `/add-teammate`, `/reactivate-team`, `/bench-teammate` and `/remove-teammate` are validated: write to a temp file, `jq empty` parse check, back up to `TEAMMATE_INFO.json.bak`, then `mv`. Nothing is written if a step fails. Every lead write therefore leaves a `TEAMMATE_INFO.json.bak` next to the registry.
- Schema doc: free-text fields such as `scope` must not contain an ASCII double quote. Use 「」/『』 or curly quotes, and keep progress notes out of the registry.
- Teammate README rules blocks (`TEAMMATE_RULES`) are backed up before an upgrade replaces them: `<README>.teammate_rules.bak.<timestamp>`, with a ⚠ warning. Previously a changed block was replaced with no backup.

### Fixed
- Idle-checkpoint hook no longer drives subagents into checkpoint loops: it exits early when the payload carries `agent_id`, which is present only inside a subagent call. The reminder text also tells a subagent, or an agent without file-write tools, to ignore it and report to whoever spawned it.
- Upgrading from v0.3.1 or earlier no longer overwrites user content written after the Troubleshooting section (for example a `<!-- USER:* -->` section). The reference block now ends at the last line that matches the framework text instead of at the end of the file.
- Upgrade writes are fail-soft and keep file modes: if a backup cannot be written the block is left as is (warned, "NOT refreshed") and the migration continues; temp files are created next to the target, so rewritten READMEs keep their permissions (previously they became 600) and a newly created `VERSION` gets the normal default mode.

### Known issues
- The validated registry write in five skills still uses a fixed `/tmp/info.json` temp path, so two leads writing at the same moment could collide, and the final `mv` is not atomic when `/tmp` is on a different filesystem from the project. Fixed in v0.5.0.
- If you upgraded to v0.3.2 from v0.3.1 or earlier, that upgrade may already have overwritten a section you had added after Troubleshooting in the top-level README (for example a `<!-- USER:* -->` section), with no backup. v0.4.0 prevents this from now on but cannot restore it. Check that README and, if something is missing, recover it from git (for example `git log -p -- _agent_team_work_zone/README.md`).
- `/add-teammate` still says "initialize per schema v1" while `/spawn-team` says v2. Harmless (it only appends an entry); corrected in v0.5.0.

### Migration (v0.3.2 → v0.4.0)
- **Required**: `bash _agent_team_work_zone/upgrade.sh` overwrites framework files, refreshes the top-level README framework / rules / reference blocks, refreshes the rules block of every lead/flat workstation README that has one, refreshes the `TEAMMATE_RULES` block of every teammate README that already has one (with backup), and writes VERSION. A teammate README without the block is left alone and gets it on its next spawn/reactivate.
- **Expect one `.teammate_rules.bak.<ts>` per teammate workstation that already had the block**: the teammate rules text changed in this release (rule 2), so every such block differs and is backed up before it is replaced. The full rules text did not change, so a lead/flat workstation only gets a `.rules.bak` if you edited its rules block or it had no markers yet.
- **No user-data migration**: existing `TEAMMATE_INFO.json` files are not modified; a registry at `schema_version: 1` with `last_checkpoint_at` keeps working and the field is ignored.
- **New files you may see**: `TEAMMATE_INFO.json.bak` (left by every lead registry write), `*.rules.bak.<ts>` and `*.teammate_rules.bak.<ts>` (left by the refresh when content differed). They are not cleaned up automatically.
- **File modes after an earlier upgrade**: upgrading to v0.3.2 could leave rewritten READMEs and `VERSION` at mode `600`. v0.4.0 keeps whatever mode a file has and does not restore it; if you see `600` there, restore it with `chmod 644 <file>`.
- **Check the ⚠ lines** the migration prints: text "taken into" a rules block is in the backup; text "kept outside" a block is untouched and may be old framework wording or your own content.

---

## v0.3.2 (2026-07-21)

PATCH (bug fix, fully backward compatible): **Work Rules and the five framework reference sections now actually refresh across upgrades on existing installs; teammate condensed rules now self-heal by replacement (eliminates dual copies)**.

### Fixed
- **Rules now refresh across upgrades**: previously the "Work Rules" section lived outside the README's `FRAMEWORK:START/END` markers, so no `upgrade.sh` run ever touched it — existing installs stayed frozen at whatever version they were first installed with. Adds independent `<!-- RULES:START/END -->` markers plus three new `common.sh` functions: `replace_marked_section` (a generic marker-block replacer), `ensure_rules_markers` (self-heals missing markers on existing installs — count-insensitive, recognizes the rules-section heading in either language, locates the rules section, and injects markers when absent), and `refresh_rules_section` (orchestration: self-heal → diff against source → back up the old block and replace only when there's an actual difference). The migration script now sweeps every workstation README (flat workstations and `<team>_team/` lead workstations), refreshing the rules section as needed.
- **Reference sections now refresh across upgrades**: the "Pre-installed Skills / General-purpose Custom Subagents / Role Archetype Quick Reference / Team-Created Role Definition Storage / Troubleshooting" sections in the README also lived outside the markers — once installed, they **never updated**, so users could be looking at a stale command/skill table. Adds `<!-- REFERENCE:START/END -->` markers plus two new `common.sh` functions: `ensure_reference_markers` (self-heals by locating the "Pre-installed Skills" heading and wrapping everything through end-of-file — the five sections form one combined block, not five separate ones) and `refresh_reference_section` (orchestration: self-heal → **unconditional overwrite**, no diff, no backup, since this content is 100% framework-owned). The migration adds one call for the top-level README only; workstation READMEs never contain these five sections.
- **README rules-section opening sentence rewritten**: the old "every agent must copy these rules in full into their own workstation README" text contradicted the new asymmetric distribution (teammates actually carry a condensed subset, not the full set). Replaced with: "these rules are framework-maintained and refresh on upgrade; flat workstations and team leads carry the full set (refreshed in place); teammates carry a condensed subset (`resources/teammate_rules.md`, written in by `/spawn-team`); do not hand-edit this block — changes are overwritten on the next upgrade; customize the user area outside the marker instead."

### Added
- **Teammate condensed-rules distribution + self-heal replacement**: adds `resources/teammate_rules.md` (a 7-rule excerpt wrapped in `<!-- TEAMMATE_RULES:START/END -->` markers, independent of the full 13-rule set). `/spawn-team` now writes this file's content into every new teammate workstation skeleton; both `/spawn-team`'s and `/reactivate-team`'s spawn prompts now include a self-heal instruction — if the teammate's README still has an old full rules section (heading matches the "Work Rules" title, not inside a `TEAMMATE_RULES` block), it **replaces** that old section with the condensed block (eliminating the old-and-new dual copy); otherwise, if there's no old section and no `TEAMMATE_RULES` block, it appends. The migration refreshes the `TEAMMATE_RULES` block on teammate READMEs that already have it, only when the content differs (no backup); teammate workstations that don't have the block yet are left untouched by the migration and get it the next time that teammate is spawned/reactivated.
- **Two teammate-rules additions**: rule 1 now notes that peer-to-peer collaboration (asking questions, sharing, challenging, helping) is encouraged and a core team value, while formal task assignment and prioritization remains the lead's coordination responsibility; rule 7 now notes that if you posted a roundtable report and every recipient has marked it RESOLVED, you archive it yourself.

### Migration (v0.3.1 → v0.3.2)
- **Required**: `bash _agent_team_work_zone/upgrade.sh` automatically overwrites framework files, refreshes the rules section, refreshes the reference section, and writes VERSION.
- **No user-data migration**: `TEAMMATE_INFO.json` `schema_version` stays 1, no field renames. Fully backward compatible.
- **Existing teammate workstations**: if a `TEAMMATE_RULES` block already exists and differs, it's refreshed automatically; if it doesn't exist yet (including workstations that still carry an old full rules section), the migration leaves it alone — the next time that teammate is spawned/reactivated, it replaces or appends per the self-heal instruction.

---

## v0.3.1 (2026-06-22)

PATCH (bug fix + UX improvement, fully backward compatible).

### Fixed
- **`bootstrap.sh` §6/§7 settings write target**: display mode (`teammateMode`) and permission mode (`permissions.defaultMode:"auto"`) now always write to the **global `~/.claude/settings.json`**. Previously they defaulted to the project-level `.claude/settings.json` — but `permissions.defaultMode` at project level is explicitly ignored by Claude Code (only the global value takes effect), and `teammateMode` is also a user-level setting with no effect at project level.

### Improved
- **`bootstrap.sh` §6 rewritten as "display mode selection"**: adds an option to enable split panes (`auto`) — previously only `in-process` (hide panes) was offered; updates stale copy (CC v2.1.179+ default is `in-process`); default highlight is "no change" (option 3).

### UX
- **`bootstrap.sh` §6/§7 and `upgrade.sh` major-version confirmation gate** replaced with arrow-key selection menus (new reusable `choose_option` function) — replaces the previous `y/n` text input.

### Docs
- Corrected `teammateMode` value table in `reactivate-team/SKILL.md` and `spawn-team/SKILL.md`: `in-process` is now the default (since CC v2.1.179); added `tmux` and `iterm2` (CC v2.1.186+); removed the invalid `split-pane` value; added user-level / per-session-override notes.

### Migration (v0.3.0 → v0.3.1)
- **Required**: `bash _agent_team_work_zone/upgrade.sh` — overwrites framework files + writes VERSION.
- **No user-data migration**: `TEAMMATE_INFO.json` `schema_version` stays 1, no field renames. Fully backward compatible.
- **Recommended after upgrade**: re-run `bootstrap.sh` to reset display-mode / permission preferences (any preferences previously written at project level were silently ignored by CC and should be set again in the global settings).

---

## v0.3.0 (2026-06-22)

MINOR (new feature, backward compatible): **Adds `CLAUDE.md` (always-loaded operating instructions)**. No breaking change.

### Added
- **`CLAUDE.md`**: always-loaded operating instructions for projects that use this framework — the operations-layer core principles (files over context, own your files, liveness, checkpoints, lead-coordinates / teammates-implement, teammate-signal interpretation) + **Coding Engineering Principles** (reproduced verbatim under the MIT License from [multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills), based on Andrej Karpathy's observations on LLM coding pitfalls; see the repo-root README acknowledgments).
- **bootstrap installs CLAUDE.md into the project root**: created if absent; if a CLAUDE.md already exists, the two sections are appended (your content is preserved), idempotent.

### Migration (v0.2.0 → v0.3.0)
- **Required**: `bash _agent_team_work_zone/upgrade.sh` auto-upgrades from v0.2.0 to v0.3.0 and installs CLAUDE.md into the project root when it re-runs bootstrap.
- **No user-data migration**: `TEAMMATE_INFO.json` `schema_version` stays 1. Backward compatible.

### Notes
- zh + en kept symmetric.

---

## v0.2.0 (2026-06-20)

Adapts to the **Claude Code 2.1.178** agent-teams API. **Requires Claude Code ≥ 2.1.178.** This release adds no new feature — it is the necessary Claude Code adaptation.

### Adapting to the 2.1.178 API changes
- **`/reactivate-team` drops Step 0**: the `TeamCreate`/`TeamDelete` tools were removed in 2.1.178. Each session auto-creates a unique session-level team (`session-<id>`), teammates auto-clean on exit, and no ghost entries accumulate on disk — so reactivate just re-spawns via `Agent(...)`.
- **`Agent(...)` spawn changes**: no longer pass `team_name` (ignored); **set no `mode`** — a teammate's permission mode can't be set per-teammate at spawn, it **inherits the lead's current mode**. For auto teammates, set `permissions.defaultMode:"auto"` or put the lead in auto first; `bootstrap.sh` now has an interactive prompt (default-on, strongly recommended).
- **Idle-hook three-tier addressing** (`teammate_idle_checkpoint.sh`): T1 payload team_name (older-CC compat) → T2 derive `${name%%-*}_team` (primary) → T3 glob fallback (>1 hits → exit 0, don't guess). Fixes cross-team same-name teammate misresolution.
- **`<slug>-<role>` naming convention**: new teammate names must be `<slug>-<role>` (slug = workstation name minus `_team`, a single token with no hyphen) so the hook can derive the workstation from the name. Existing legacy names are covered by the T3 fallback and are not force-renamed.
- **bootstrap CC floor** raised to `2.1.178`; below that it hard-stops.

### Migration (v0.1.0 → v0.2.0)
- **Required**: `bash _agent_team_work_zone/upgrade.sh` auto-upgrades from v0.1.0 to v0.2.0 (overwrites framework files + writes VERSION + prints the breaking-change notice).
- **No user-data migration**: `TEAMMATE_INFO.json` `schema_version` stays 1, no field renames.
- **Confirm Claude Code ≥ 2.1.178 before upgrading.** On CC ≤ 2.1.177, stay on v0.1.0.

### Notes
- zh + en kept symmetric.
- This release is **team-only**: the session-level team is auto-created/cleaned by Claude Code.

---

## v0.1.0 (2026-06-12)

**Initial public release** — a complete multi-agent collaboration framework.

### Contents

- Complete multi-agent collaboration framework (file-based, 12 working rules, flat + team hybrid architecture)
- Skills, subagents, hooks, role archetypes, bootstrap toolchain
- One-button `upgrade.sh` (pulls latest from GitHub main)
- Friendly `install.sh` first-time install entry point
