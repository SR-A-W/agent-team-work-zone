---
name: reactivate-team
description: >
  Team lead 在 session 重启后调用，读 TEAMMATE_INFO.json 重建 team：
  为每个 active teammate 用 Agent 工具 spawn 新 session（被恢复成员的 name 沿用登记表里的原名（<slug>-<role>）；权限模式继承 lead，不在 spawn 时单设），
  引导它读自己工位的 working-context.md（Part A 快照 + Part B 工作日志）恢复状态。
  无参调用只唤醒 active/idle，**跳过 benched**（临时下线）；`/reactivate-team <name>`
  单独唤回指定的（通常是 benched）teammate。这是"跨 session 团队恢复"的唯一方式——
  Claude Code 不会自动 respawn teammate。
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Bash Agent
---

<!--
[KEEP IN SYNC WITH /checkpoint]
working-context.md 是两段式：Part A = 9 节当前态快照；Part B = 追加式工作日志。
此处引导新 teammate 读取的结构（Part A 9 节 + Part B 日志）必须与 /checkpoint 写出的
完全一致。改动任一 section 名称/编号/语义，或 Part B 的存在/读取方式，
也要同步更新 resources/skills/checkpoint/SKILL.md。
-->

# Reactivate Team — 重建 Team 并让每个 teammate 自恢复

## 身份前置检查

**必须在 team lead 上下文中调用**。判断：

1. 先从对话 context 推断——你是否已经清楚自己是 team lead？（工位目录以 `_team` 结尾且含 `roundtable/`、`TEAMMATE_INFO.json`）
2. 推断不出 → Glob `_agent_team_work_zone/*_team/README.md`，读 README 匹配对话历史
3. 如果**不是** team lead → **立即停止**并告知用户："此 skill 只能在 team lead 上下文中使用。当前是扁平工位/teammate。"

## 调用形态：无参全量恢复 vs 指定单个唤回

本 skill 有两种调用：

- **`/reactivate-team`（无参）**——session 重启后的常规全量恢复：唤醒所有 `status ∈ {active, idle}` 的 teammate，**跳过 `benched`**（临时下线的）。这是默认。
- **`/reactivate-team <name>`——单独唤回一个指定 teammate**（典型用于把一个 `benched` 的唤回，也可强制单独重建某个 active）：只 spawn 这一个 name（Step 3）。成功后若它原本是 `benched`，改回 `active` 并清掉 `benched_at` / `bench_reason`（详见 Step 4）。
  - **无 team 注册预处理（CC ≥2.1.178）**：直接 spawn 即可。会话级 team 由 Claude Code 自动管理，无需（也无法）`TeamCreate`/`TeamDelete`——单独唤回不会干扰本 session 里其他正活着的 teammate。

> **benched 由谁决定唤回**：是否唤回某个 benched teammate 是 **team lead 的常驻管理判断**（见 README 工作守则）——lead 在任何环节（尤其派活 / 开始某任务前）发现需要某 benched 专长，就向用户提议，经同意（或用户主动点名）后用 `/reactivate-team <name>` 执行。**无参调用绝不自动唤醒 benched，也不让用户在清单里勾选**——状态表对用户是黑箱。

## 前提：如何判断 teammate 是否存活

**核心规则（时序判断，不是查文件）**：

> 一个 teammate 存活，当且仅当它是**当前这条未中断的 lead session** spawn 的、且此后 session 没有重启过。任何 session 重启（SSH 断 / tmux 崩 / `/resume` / 进程退出）⇒ 该 team 所有 teammate 必然全部死亡，无例外。

把判断逻辑从"我去查文件看它活没活"扭转成一个时序问题：**这些 teammate 是我【这条命】里 spawn 的吗？不是 → 全死，必须 reactivate。** 永远不要靠查文件来判断存活。

### 四个"非证据"陷阱（逐条点名）

以下证据**全部无效**，不能用来推断 teammate 存活：

1. **`config.json` / 任何磁盘 team 文件里有该 member 条目** → ✗  
   磁盘上的 team 文件记录的是历史注册，不反映任何进程是否存活。（CC ≥2.1.178：会话级 team 由 Claude Code 自动建、自动清理，跨 session 不保留——但你仍**不能**靠任何磁盘文件推断存活，唯一权威信号是同 session 内的 SendMessage 回执。）

2. **inbox 里有它的消息（无论 read/unread）** → ✗  
   `inboxes/` 是磁盘残留文件，不随 session 清理，死团队的消息能留存数十天。读到旧消息**不代表对方刚回话**——这是最大的误判陷阱。

3. **`TEAMMATE_INFO.json` 里 `status:active`** → ✗（**最常见且最离谱的误判**）  
   `TEAMMATE_INFO.json` 是 lead 手动维护的静态文件，与任何运行时进程零关系。`status:active` 只是 lead 上次操作时的主观标记，和 teammate 是否真的活着毫无关联。

4. **teammate 有输出但未用 SendMessage** → ✗  
   Plain reply 跨不了 agent 边界——lead 根本看不到 teammate 的普通输出。输出只存在于 teammate 自己的 session 上下文里，对 lead 不可见。

### 唯一可靠的正向存活信号

**同 session 内收到该 teammate 的 SendMessage 回应。**  
主动 ping（SendMessage → 等对方 SendMessage 回执）是确认 teammate 当前存活的唯一可靠方法。没有回执 = 存活未知 = 视为死亡。

### 回执会过期；最常翻车的不是用户误调，而是 lead 自以为 teammate 还活着

实践中，几乎从不是"用户误调 `/reactivate-team`"，而是 **lead 没当场确认、却仍以为 teammate 活着**——拿几轮前的旧回执、或 `TEAMMATE_INFO.json` 的 `status:active` 当现状。守住两条：

- **回执是【时间点信号】、会过期**：几轮前活着 **不代表现在活着**，中间一次 teardown / 重启就全没了。**每次**要基于"活/死"下判断时（**包括"他们还活着、不用 reactivate"这种反向判断**），都必须**当场重新验证、绝不引用早先的回执**。
- **最快最硬的探活 = 扔一个 ping、直接读 `SendMessage` 的返回**（不用干等"窗口内无回复"那种慢判断）：
  - 返回 `success:true`（`Message sent to X's inbox`）→ 注册还在；但仍需等**回复**才算确认存活。
  - 返回报错说没有这个名字的 agent 能收消息（目前见过的原文有 `No agent named 'X' is currently addressable` 和 `No agent named 'X' is reachable.`；以后措辞变了，只要意思是"找不到 / 联系不上叫这个名字的 agent"，都按这一条处理） → **注册已无 = 确定死亡**（即时、同步）。
  - **早先发送成功、现在发送失败** = 中间发生过 teardown，此前的"活着"已作废，必须 reactivate。

### Compaction ≠ 重启；怀疑已死，先 ping 再下结论

**context compaction（上下文压缩）发生在同一进程内，不杀 teammate**——压缩后早先 spawn 的 teammate 通常仍活着。所以"session 重启 ⇒ 全死"只适用于**真重启**（startup / resume / 进程退出），**不适用于压缩**。`SessionStart` hook 已按 `source` 区分文案（compact 时会提示"很可能仍活、先 ping"），但**无论 hook 说什么**：在向用户报告某 teammate 已死、或决定 reactivate 之前，**都要先 ping、等本 session 回执**——这是唯一权威判据。别把保守默认（"假定已死"）当成既成事实汇报。

---

## 流程

> **不再有 Step 0（CC ≥2.1.178）**：旧版需要先 `TeamDelete` → `TeamCreate` 重建 team 注册并清残留 ghost；这两个工具在 2.1.178 **已被删除**。新版每个 session 启动时**自动**创建唯一的会话级 team（名形如 `session-<id>`），teammate 退出时**自动清理**，磁盘不再累积死成员 ghost。因此 reactivate **直接从 Step 1 开始**——读 `TEAMMATE_INFO.json`、确认、逐个用 `Agent(...)` spawn 即可，无需任何 team 注册预处理。spawn 时**不传 `team_name`**（已被忽略），teammate 由 `Agent` 自动并入当前会话级 team。

### Step 1: 读 TEAMMATE_INFO.json

路径：`_agent_team_work_zone/<your_team>/TEAMMATE_INFO.json`

**第一步动作——先校验能否解析**：在读 `active_teammates` **之前**，先在一条 Bash 命令里运行：

```bash
_root='<项目根>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # Windows 上用安装程序放的 jq.exe；<项目根> 填包含 _agent_team_work_zone/ 的目录的绝对路径，原样粘贴（反斜杠写法也可以）
jq empty < "<路径>"
```

（另一种写法，Windows PowerShell：`Get-Content -Raw -Encoding utf8 <路径> | ConvertFrom-Json | Out-Null`。）**命令没找到（例如 `jq: command not found`）不算解析失败**：先补上 jq（或上面的 PATH 行）再重跑。解析失败 → **立即停止、不 spawn 任何 teammate**，按下方"如果 TEAMMATE_INFO.json 格式坏了"给出恢复指引。解析通过才继续。（否则坏 JSON 会拖到 spawn 后才炸——那时机器已重启、teammate 早已全死，检测点落在不可逆步骤之后。）

**无参调用**：从 `active_teammates` 里筛出**待唤醒集** = `status ∈ {active, idle}`（**排除 `benched`**；`failed_to_reactivate` 由用户决定是否重试，默认不自动纳入）：
- 文件不存在 → 告知用户"本 team 从未 spawn 过 teammate（TEAMMATE_INFO.json 不存在）"，退出
- 文件存在但待唤醒集为空 → 不唤醒任何成员：跳过 Step 2–4，但**仍做 Step 4b 和 Step 5**（后台脚本方式没有查看成员，其余成员又都 benched 时，后台查看要靠 Step 4b 重新启动）。Step 5 的汇报写"没有需要恢复的 active teammate（可能都 offboarded 或 benched 了）"，若存在 benched 附一行只读 FYI（见 Step 2），再写 Step 4b 的结果或没接上的原因；Step 4b 没有要做的就不写这一行
- 待唤醒集非空 → 继续

**`/reactivate-team <name>` 指定调用**：直接在 `active_teammates` 里定位该 `<name>`（无论其 status 是 active / idle / benched / failed_to_reactivate）；找不到 → 告知用户该 name 不在 active_teammates（可能已 offboarded），退出。待唤醒集 = 仅这一个。

### Step 2: 向用户展示现状

列出每个 active teammate 的信息给用户看：

```
Team: <team_name>
需要恢复的 teammate（status ∈ active/idle）: N 个

1. <name>
   - 角色来源: <role_source.type> (<path or subagent_name>)
   - 模型: <model>
   - 最初 spawn 时间: <spawned_at>
   - 最后 checkpoint 时间: <`verify`（见下）给出的 `last=` 值，并写距今多久 | "不全：<缺什么>" | "从未 checkpoint"（`missing`）>
   - 之前被 revive 过: <revived_count> 次
   （是 /remote-collab 的查看成员时，名字后面加注："（/remote-collab 的查看成员；恢复后会自动接着定时查看）"）

2. <name>
   ...

[FYI — 仅当存在 benched 时显示，只读、不要求确认]
另有 K 个 benched teammate（临时下线，本次不唤醒）：[<benchedA>, <benchedB>]
如需唤回其中某个，请告知，我会用 /reactivate-team <name> 单独恢复。

确认开始 reactivate 吗？
（我将为每个待唤醒 teammate spawn 一个新 session，引导它读 working-context.md 自恢复。
如果某个 teammate 最后 checkpoint 时间距今很久，它可能无法完整恢复——请你决定是否仍要恢复它。）
```

> **"最后 checkpoint 时间"的来源**：列清单前，对待唤醒集里的每个成员运行
>
>     bash "{project_root}/_agent_team_work_zone/resources/scripts/atwz_checkpoint_write.sh" verify "<它工位的绝对路径>"
>
> 它输出一行：`ok last=<时间>`（文件里 `_Last updated:` 的值，由 `/checkpoint` 的脚本写；升级前写的文件会多一个 ` written_by_hand`，无妨）、`incomplete: <缺什么>`，或 `missing`。清单里"最后 checkpoint 时间"用 `last=` 的值；`incomplete` 和 `missing` 在清单里标出来。此时成员不在线，读它的文件不算"在它干活时去读"。teammate **不再**往 `TEAMMATE_INFO.json` 写 `last_checkpoint_at`（schema v2 已移除，见 `docs/teammate_info_schema.md`）；旧装机残留的这个字段**容忍但忽略**。

> benched 的那行纯属告知——**不要**让用户在此勾选唤醒哪些，也**不要**把 benched 计入"确认 reactivate"的范围。

等待用户确认。**不要没经用户同意就开跑**——每次 Agent 工具调用都消耗 token。

### Step 3: 逐个 reactivate

对**待唤醒集**里的每个 teammate（Step 1 已按调用形态筛好——无参时即 `status ∈ {active, idle}` 按数组顺序，指定调用时即那一个）：

临时成员不在登记表里，本 skill 不恢复它们；重启前没收尾的临时成员，其工作只剩它写到磁盘的部分。（登记成员：有工位、在登记表里；临时成员：传了 `name` 的 Agent 调用，没有工位、不在登记表里；子代理：不传 `name` 的调用。前两种在 Claude Code 里都叫 teammate。）

**3.1 准备 spawn prompt**（关键：引导 teammate 读自己工位自恢复）。`{last_checkpoint_time}` 填文件里 `_Last updated:` 的值（即 Step 2 的 `last=`），没有就填 `unknown`：

> **`{project_root}` 必须填绝对路径**——即直接包含 `_agent_team_work_zone/` 的那个目录的绝对路径——通常就是你自己的 session 启动时所在的目录。`git rev-parse --show-toplevel` 只能作参考：先确认 `_agent_team_work_zone/` 就在它下面再用，因为项目只是某个更大仓库的子目录时，它指向的是外层仓库。teammate 的工作目录不一定是项目根（实测：某 teammate 进程运行在 `…/_agent_team_work_zone/<team>`），它的 Bash 里也没有 `CLAUDE_PROJECT_DIR`，所以 prompt 里的相对路径可能失效——`.started` 会写失败而无人察觉。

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

**3.2 调用 Agent 工具** spawn：

```
Agent(
    description="Reactivate <name>",
    subagent_type="<根据 role_source 决定>",   # e.g., "general-purpose" / "tracker" / etc.
    model="<model from TEAMMATE_INFO.json>",
    name="<slug>-<role>",                       # 关键：它在 team 里的 name（沿用登记表里的原名 <slug>-<role>）
    prompt="<上面的自恢复 spawn prompt>"
)
# 注意（CC ≥2.1.178）：不再传 team_name——已被忽略；teammate 由 Agent 自动并入当前会话级 team。
# 也不传 mode：teammate 权限模式无法在 spawn 时单设，继承 lead 当时的模式（要 auto 就让 lead 处于 auto / 设 permissions.defaultMode:"auto"）。
```

**模型只按登记表**：重新派生不读 `model_policy.json`，已有成员不会因为策略改了而被换掉；也不传 `effort`（它对成员不起作用，成员的思考强度跟着 lead）。用户在对话里点名要换模型的，先按 lead README 里"给成员换模型或思考强度"一段改登记表，再派生。

**subagent_type 选择规则**：
- `role_source.type == "subagent"` → `subagent_type: role_source.subagent_name`（引用通用 subagent）
- `role_source.type == "archetype"` 或 `"tier2"` 或 `"inline"` → `subagent_type: "general-purpose"`（通用 agent，具体角色靠 spawn prompt 注入）

**3.3 接收响应 + 记录结果**：

二元判定：
- **成功**：在本 session 收到该 teammate 的 SendMessage 回执（内容含 "Resumed from checkpoint at X. Ready."）→ 标记成功
- **失败/状态未知**：未收到 SendMessage 回执（含超时）→ 先按下方「约 10 分钟仍无回执」排查，再告警给用户，由用户决定（重试 spawn / 检查 working-context.md 是否损坏 / 或 /remove-teammate 移除）；**不假定成功**

**模型核对（成功时）**：回执末尾是 `Model: <name>, ID: <id>`，由 teammate 从自己的系统提示中原样引用。在 Step 4 把该 ID 记为 `model_resolved`。再与登记表的 `model` 及该 teammate README 的「模型 / Model」行比对：别名（`haiku` / `sonnet` / `opus` / `fable`）只要 ID 中包含它（不分大小写）即算一致；具体 ID 则须完全相等。不一致时，在 Step 5 汇报里**标出**——不改登记表的 `model`（它记录的是 spawn 时请求的值，用别名可能是有意的），也不改 teammate 的 README（rule #1；请该 teammate 在下次 /checkpoint 时自己改）。若回执写的是 `Model: not stated` 或没有 ID，不写 `model_resolved`，汇报"模型未确认"。这只是**交叉核对，不是保证**——ID 是 teammate 从系统提示里自报的。

**守则备份（成功时）**：若回执还带有 `Rules healed; old section backed up to <file>`，说明该 teammate 的 README 里有旧守则区并已被替换；备份里保存着那段旧内容，包括写在守则后面的用户笔记。在 Step 5 汇报里提一句，方便用户把不属于守则的内容恢复回去。 回执若带有 `ACK <id>`（例如 `ACK R-20261004-1`），把 RULES_LEDGER.md 里对应的行填上。

**checkpoint 不全（成功时）**：回执行末带 `Checkpoint incomplete: <缺什么>`，或 Step 2 的 `verify` 报 `incomplete` / `missing`，说明该成员在线、但它的文件没能告诉它全部情况。在 Step 5 汇报里单列一行，写明缺什么，并建议用户：把它最近在 roundtable 里的报告和登记表里的任务告诉它，再让它跑一次 `/checkpoint`。在这之前不给它派别的活。

**没读完的文件（成功时）**：回执里带有 `Unread: <文件>`，说明该 teammate 没把这个文件读完。给它派活之前，先让它（按读取提示给的 offset）把文件读完并确认。

**过期和未整理格式的承诺（成功时）**：回执里带有 `Overdue commitments: <数量> (oldest <日期>)` 或 `Unformatted commitments: <数量>` 时，该 teammate 会在回执之后紧接着另发一条消息列出这些条目；读那条消息，逐条裁定：已兑现、继续保留，或作废。把裁定发给该 teammate，由它自己改 `commitments.md` 并引用你的裁定原话（rule 1：你不改它的文件）。"继续保留"会在条目上记下当天的确认日期，14 天内不会再被报出来。未整理格式的条目，由它在下次 checkpoint 时改成标准格式。在 Step 5 汇报里列出数量。

**约 10 分钟仍无回执——查明原因，绝不自动重派。** spawn 前记下每次 Agent 调用的时间（"本次 spawn 时间"），精确到秒（例如 `date -u +%s`；与 `.started` 的 mtime `stat -c %Y` 比较）。对迟迟没有回执的 teammate：
1. **若团队在 tmux 分屏中运行（尽力而为；Windows 上没有 tmux，跳过这一项）**：查它的分屏——`jq '.members[] | {name, tmuxPaneId, backendType}' < ~/.claude/teams/<当前 session 级 team>/config.json`——再用 `tmux capture-pane -p -t <tmuxPaneId>` 读屏。该配置文件和字段是 Claude Code 内部实现，不是公开接口：文件或字段不存在、或读屏失败，就直接进入第 2 步，**绝不把查找失败当成关于该 teammate 的证据**。若屏上是确认界面，告诉用户："<name> 停在它分屏的确认界面上，请到那里确认一下。"不重派。
2. **查看 `teammates/<name>/.started`**（由 spawn prompt 的第 0 步写入）：
   - **不存在，或其 mtime 早于本次 spawn 时间**（上一次 spawn 留下的旧文件）→ 该 teammate 连第 0 步都没执行：卡在启动确认界面或工具权限确认上，或启动失败——也可能是第 0 步写文件失败（单凭缺一个文件，证据很弱）。告诉用户。
   - **存在且晚于本次 spawn 时间，但没有回执** → 它已开始工作，可能正处在一个很长的回合里（发给 teammate 的消息只在它的回合结束时送达——在分屏模式、Claude Code 2.1.283 上观察到；同进程模式未测试）。继续等，或查看它已产出的东西（产物、`git log`）。
3. **任何情况都先告诉用户**，并列出可能原因（停在确认界面、仍在忙、已死亡）。**绝不自动重派**——第一个还活着时再 spawn 同名 teammate，会得到带后缀的 `<name>-2`，变成两份。只有用户明确同意才重派。

> **重要**：磁盘 artifact（`working-context.md` 的内容与 mtime）只能帮你了解 reactivate **之前**的状态，绝不能作为**本次 reactivate 是否成功**的判据——spawn 成功还是失败，这些静态文件都一样，不反映本次运行时事实。见本技能开头"前提"段。

### Step 4: 更新 TEAMMATE_INFO.json

对每个被唤醒的 teammate（无论成功失败）更新：

- 成功：
  - `spawned_at` 更新为当前时间
  - `revived_count` 加 1（`revived_count` 只在成员工位下的 working-context.md 是一份真的 checkpoint 时才加 1；真的 checkpoint 指文件里有一行以 `_Last updated:` 开头（派生前建的骨架占位文件没有这一行）。）
  - `status` 置为 `active`（若原为 `benched` / `idle`，一并转正）
  - 若原为 `benched`：**删除** `benched_at` 和 `bench_reason` 字段
  - `model_resolved` 写为回执中的模型 ID（可选字段；回执没给 ID 就保持不变）
- 失败：
  - `status` 改为 `failed_to_reactivate`
  - 不更新 spawned_at（若原为 benched，benched 字段保留，便于稍后重试）

全局：
- `updated_at` 改为当前时间

用 jq 示例（对每个成功的 teammate，替换 N=name）——**带校验的原子写入**：self-gen UTC 时间戳 + `jq --arg`（自动转义，杜绝自由文本里的 ASCII 引号破坏 JSON）+ 写临时文件 → `jq empty` 解析校验 → 备份 `.bak` → 原子 `mv`；任一步失败即不落盘、保留原文件。
```bash
_root='<项目根>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # Windows 上用安装程序放的 jq.exe；<项目根> 填包含 _agent_team_work_zone/ 的目录的绝对路径，原样粘贴（反斜杠写法也可以）
info=_agent_team_work_zone/<your_team>/TEAMMATE_INFO.json
# 临时文件建在注册表旁边（mv 是原子的，也不与别人共用 /tmp 下的同名文件），并用 cp -p 先复制一份，让注册表保持原有的文件权限
# 只在工位里是真的 checkpoint 时 revived_count 加 1
grep -q '^_Last updated:' "$(dirname "$info")/teammates/N/working-context.md" 2>/dev/null && inc=1 || inc=0
tmp="$(mktemp "$(dirname "$info")/.info.XXXXXX")" && cp -p "$info" "$tmp" \
  && jq --arg name "N" --argjson inc "$inc" --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
   '.active_teammates |= map(if .name == $name then .spawned_at = $ts | .revived_count += $inc | .status = "active" | del(.benched_at, .bench_reason) else . end) | .updated_at = $ts' \
   < "$info" > "$tmp" \
  && jq empty < "$tmp" \
  && cp "$info" "$info.bak" \
  && mv "$tmp" "$info" || rm -f "$tmp"
```
若回执给出了模型 ID，再加 `--arg mid "<ID>"`，并在同一个 `if .name == $name then … end` 分支里加 `| .model_resolved = $mid`。

### Step 4b: 接着远程协作

只在**无参调用**时做（待唤醒集为空时也做，见 Step 1）；`/reactivate-team <name>` 单独唤回时跳过本步（`/remote-collab start` 会用单独唤回叫回查看成员，再自己发"开始"消息，这样不会发两遍）。Step 2 清单里查看成员那一项已加注"恢复后会自动接着定时查看"，用户在 Step 2 的确认也覆盖本步，不另外再问。

按顺序判断：

1. `<团队目录>/remote_collab.json` 不存在 → 跳过本步。存在但 `jq empty` 不过（同一条 Bash 命令里先放 PATH 行，见本技能代码块的第一行） → 跳过本步，Step 5 加一行"remote_collab.json 解析失败，定时查看没有接上"。
2. `stopped_at` 不为 null → 跳过（用户停过协作；查看成员这时已是 benched，无参调用本来就不唤醒它）。
2b. `watch_mode` 为 `"script"`（后台脚本方式）→ 不涉及成员，不走下面第 3–6 条：照 `/remote-collab start` 前提检查的第 3、4 条做；都过 → 按 `/remote-collab` 的"后台脚本方式"一节启动一轮后台 watch（先 watch-stop 再 watch），Step 5 加一行"远程协作：后台查看已重新启动（每 <script_interval>）"；任一条不过 → 不启动，把原因写进 Step 5。第 7 条照样适用。没有 `watch_mode`，或为 `"teammate"` → 照下面原有的判断。
3. `watcher` 为 null（手动模式）→ 跳过。
4. 在登记表里找 `watcher` 那个名字：
   - 不在登记表 → 跳过，Step 5 加一行"配置里的查看成员不在登记表，要接着定时查看请运行 /remote-collab start"。
   - 本次 Step 3 成功叫回（回执已到）→ 进入第 5 条。
   - 本次叫回失败（`failed_to_reactivate`）→ 不重试；Step 5 照常列在失败里，并加一行"定时查看没有接上"。
   - `status` 是 benched（`stopped_at` 为 null 却是 benched：通常是 lead 为上下文过长让它临时下线、还没重新派生，会话就断了）→ 不唤回（无参调用绝不唤醒 benched），Step 5 加一行："查看成员处于临时下线，但协作没有停止；要接着定时查看，就说'接着远程协作'，我会运行 /remote-collab start。"
5. 照 `/remote-collab start` 前提检查的第 3、4 条做（能 fetch；远端没有别人改同名团队目录）。任一条不过 → 不发"开始"消息，Step 5 把原因告诉用户（第 4 条不过时，说明改名步骤在 `/remote-collab` 的 start 第 4 条里）。
6. 都过 → 给查看成员发 `/remote-collab` 里"派生查看成员"一节的那条"开始"消息（间隔取配置里的 `interval`），等它回第一次查看的那一行。
7. 不重写配置、不再问推送许可、不改 lead README（这些只有 `/remote-collab start` 才做）；配置里的 `started_at` 不动。

### Step 5: 汇报给用户

输出 summary：

```
Team <team_name> reactivated:

✅ Successfully resumed (N 个):
- <name1>: "Resumed from checkpoint at <ts>. Ready." — model ID: <id | unconfirmed>
- <name2>: ...

⚠ Model mismatch（仅当存在时）: <name>: registry `<model>` / README `<model>` vs reported `<id>`
⚠ Rules backup（仅当存在时）: <name>: old rules section saved to <file> — 请检查其中是否有你自己的笔记
⚠ Unread files（仅当存在时）: <name>: <file> — 已让它先读完再派活
⚠ Checkpoint 不全（仅当存在时）: <name>: <缺什么> —— 建议：把它最近的 roundtable 报告和登记表里的任务告诉它，再让它跑一次 /checkpoint
⚠ Overdue / unformatted commitments（仅当存在时）: <name>: 过期 <数量>（最早 <条目作出的日期> | 无日期）、未整理格式 <数量> —— 已逐条裁定：已兑现 / 继续保留 / 作废

❌ Failed to reactivate (M 个):
- <name3>: <reason>

Status updated in TEAMMATE_INFO.json.
远程协作（仅当 Step 4b 做了或要提示时）: 已接着定时查看（每 <间隔>），第一次查看：<结果> | 后台查看已重新启动（每 <script_interval>） | <没接上的原因>
注：刚唤醒的成员在唤醒后 15 分钟内不会收到 checkpoint 提醒（这是有意的：此时它的全部状态就是工位文件）；15 分钟后照常提醒。

Next steps:
- 如果有 failed teammate，请决定是：(a) 手动调试（检查 working-context.md 是否损坏），
  (b) /remove-teammate 移除它，(c) /add-teammate 重新招募
- 所有成功的 teammate 都已经 idle 等待你派发任务。你可以通过 SendMessage 给
  它们下一步指令，也可以先让它们 /check-inbox 看看有没有未处理工作
```

## 特殊情况处理

### Ghost collision（死成员名字残留）——CC ≥2.1.178 起不再发生

旧版（CC ≤2.1.177）：磁盘 `config.json` 的 `members` 数组会残留上次 session 的死 in-process 成员（ghost），用原名 spawn 会被自动加 `-2/-3` 后缀、导致名字漂移、`SendMessage` 找不到人——旧版靠 Step 0 的 `TeamDelete`→`TeamCreate` 清场根治。

**CC ≥2.1.178 已无此问题**：每个 session 的会话级 team 在退出时**自动清理**，磁盘不再累积 ghost；新 session 用原名 spawn 不会撞残留、不会被加后缀。因此本 skill **删掉了 Step 0**，正常流程下 spawn 直接拿回原名。

> 若仍偶遇名字被加后缀（极少见，例如同 session 内同名重复 spawn）→ 把该 teammate 标 `failed_to_reactivate` 告知用户；或接受新名字并**同步更新 TEAMMATE_INFO.json 里该成员的 name**（否则后续 `SendMessage` 找不到它）。

### 如果 working-context.md 损坏

Step 2 的 `verify` 在派生前就会标出来；spawn prompt 也告诉成员不要编内容，回执行末加 `Checkpoint incomplete: <缺什么>`，等 lead 的消息。按 3.3 的"checkpoint 不全"处理。

### 如果 TEAMMATE_INFO.json 格式坏了

停止 reactivate、**不 spawn 任何 teammate**（避免留下半个残缺 team），告知用户"TEAMMATE_INFO.json 解析失败"。不要尝试自动修复——但要给出**具体的恢复指引**（检测点本就落在不可逆的重启之后，一条现成的还原命令能显著缩短停摆）：
- 若 `TEAMMATE_INFO.json.bak` 存在且能解析（`jq empty < <路径>.bak`，同一条 Bash 命令里先放 PATH 行，见本技能代码块的第一行）→ 展示差异、给出还原命令：`cp _agent_team_work_zone/<your_team>/TEAMMATE_INFO.json.bak _agent_team_work_zone/<your_team>/TEAMMATE_INFO.json`（`.bak` 由带校验的写入路径产生，见 Step 4）。
- 否则回退到 git：`git show HEAD:<相对路径>/TEAMMATE_INFO.json`（确认可解析后据此还原），把命令交给用户。
- 让用户执行还原、确认可解析后，再重跑 `/reactivate-team`。

### 终端 / tmux 相关（仅在 spawn 报 tmux 错、或想调显示/持久化方式时看）

> tmux **不是** agent team 的必需品——in-process 模式在任何终端都能跑完整 team 功能。Windows 上没有 tmux，只有 in-process 一种显示方式。本段仅在遇到下列报错、或你想改显示/持久化方式时才相关，正常流程**无需理会**。

**两个 tmux spawn 报错的含义**（硬性版本/环境检查由 `bootstrap.sh` 负责，本 skill **不**自己跑检查）：
- `Failed to create teammate pane: size invalid` → 你在 tmux 内、但 tmux 版本太老（< 3.0）。升级 tmux ≥ 3.0（3.6a 实测 OK），或退出 tmux 改用 in-process。
- `Could not determine current tmux pane/window` → PATH 里的 tmux 与当前 session（`$TMUX` socket）的 tmux 不是同一个（多版本共存）。让 PATH 指向启动当前 session 的那个 tmux。
- 这两个错 **bootstrap 会在你进 tmux 后预先拦截并诊断**——看到就**重跑 bootstrap**，按它的指引修。

**`teammateMode`（显示方式，settings.json 字段）**：

| 值 | 行为 |
|---|---|
| `in-process` | 所有 teammate 在主终端，↑↓ 选 + Enter 查看/发消息；任何终端可用。**默认（自 CC v2.1.179）** |
| `auto` | 在 tmux session 内**或** iTerm2 里 → 分面板；否则回落 in-process |
| `tmux` | 启用分面板，自动探测用 tmux 还是 iTerm2 |
| `iterm2`（CC v2.1.186+）| 显式用 iTerm2 原生分面板（需 `it2` CLI） |

- `teammateMode` 是**用户级**设置（`~/.claude/settings.json`）；也可 `--teammate-mode` 单会话覆盖；分面板需 tmux 或 iTerm2。**别手改 settings.json**——重跑 `bootstrap.sh` 的"显示模式选择"菜单（它写**全局** `~/.claude/settings.json`）。
- **强烈推荐把 Claude Code 跑在 tmux session 里**（即使显示用 in-process）：关终端 / SSH 断连时 tmux 保住进程、session 不中断，**直接少触发本 skill（`/reactivate-team`）**。装不装 tmux、跑不跑在 tmux 内都不影响 team 功能，但跑在 tmux 内能省去频繁重建 team。详见 `docs/user_manual.md` 的 tmux 部分。

## 不要做的事

- **不要**在 reactivate 过程中让老 teammate 和新 teammate 共存（会导致混乱）——reactivate 的前提是老 session 已经完全死掉
- **不要**修改 teammate 工位下的任何文件（rule #1，尤其是 working-context.md）——只有 teammate 自己能改
- **不要**一次 reactivate 非常多 teammate（>5 个）——每个都是独立 Agent 调用，token 消耗线性累加。如果 team 规模大，分批进行

## 为什么有这个 skill

Claude Code 的 agent-teams 特性**不保存 teammate 的 session**。当 lead session 崩溃或退出：
- `~/.claude/teams/<team>/config.json` 的 metadata 残留
- `~/.claude/teams/<team>/inboxes/` 的邮箱消息残留
- **但 teammate session 全部消失**

本 skill 通过"读 `TEAMMATE_INFO.json` + 用 Agent 工具重新 spawn + 引导 teammate 自恢复"这个 3 步链路，把"恢复 team"从 Claude Code 不可能的事变成可能。

配合：
- Rule 13（teammate 工位自维护 + checkpoint 义务）
- `/checkpoint` skill（teammate 写 working-context.md）
- `.claude/settings.json` 的 `SessionStart` hook（lead 一启动就被提醒运行 `/reactivate-team`）
- `docs/teammate_info_schema.md`（数据结构参考）
