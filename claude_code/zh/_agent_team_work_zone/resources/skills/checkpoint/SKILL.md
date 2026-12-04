---
name: checkpoint
description: >
  Teammate 把当前工作状态写到自己工位的 working-context.md：Part A 当前态快照（覆写）
  + Part B 工作日志（追加，含近期对话与关键往来原文），并按需追加 completed.md。
  由 TeammateIdle hook（按 checkpoint 脚本记下的时间做检查，未通过就以 exit 2 拦下 idle 并提醒）自动触发，
  或 lead 明确要求，或手动调用。**不是 /compact**——不破坏当前 context。
  Rule 13 规定 teammate 有义务定期调用本 skill。
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Bash
---

<!--
[KEEP IN SYNC WITH /reactivate-team]
working-context.md 现为两段式：Part A = 下面的 9 节当前态快照（覆写）；
Part B = 追加式工作日志（近期对话 + 关键往来原文 + 最近 3-4 轮逐字）。
Part A 的任何 section 名称/编号/语义改动，以及 Part B 的存在与读取方式，
都必须同步更新 resources/skills/reactivate-team/SKILL.md——它是对面的读者，
spawn 时引导新 teammate 读这两段恢复状态。
九节标题和 Part A/B 标题行的固定文字在 resources/scripts/atwz_checkpoint_write.sh
（写入并核对这份文件的脚本）里也有一份，改一处要同时改另一处。
-->

# Checkpoint — Externalize Working Context

## Critical Constraints

- **绝对不要调 `/compact`** 或任何会修改当前 context window 的命令。本 skill 是**非破坏性**的——只从 live context 读取信息后写入 `working-context.md`。当前 session 的 context 必须保持完整。
- **working-context.md 是两段式**：**Part A — 当前态快照**（9 节，**每次覆写重生**，可借此纠错）+ **Part B — 工作日志**（append-only，**每次追加一条**带时间戳条目，形成连续 work history）。
- **结构和时间由脚本写，不由你写**：`atwz_checkpoint_write.sh begin` 建两份小草稿；你填草稿；`atwz_checkpoint_write.sh finish` 核对没有缺项，才组装出新的 `working-context.md`。你不直接改 `working-context.md`，也不必读整份旧文件。`finish` 核对不过时，旧文件原样不动。**不要重写或删除 Part B 的历史条目**；对旧条目唯一的改动——把上一条的逐字原文降级为纪要——由 `finish` 用你在草稿里写的那一句来做。
- 写入路径是 `_agent_team_work_zone/<team_name>/teammates/<self_name>/working-context.md`。从对话 context 里知道自己的 name（spawn prompt 里有，不依赖环境变量）。
  - 这里的 `<team_name>` 指**工位目录名**（形如 `architect_team`），不是 `Agent` 的 `team_name` 参数（CC ≥2.1.178 已忽略后者）。新命名下你的 name 形如 `<slug>-<role>`，工位目录 = `${name%%-*}_team`（name 第一个连字符前的 slug 加 `_team`）；spawn prompt 里若仍带 team_name 只是冗余，以你的 name 派生为准。

## 身份前置检查

在开始前，确认你是 teammate（不是 lead）：

- 你的工位应该在 `_agent_team_work_zone/<team_name>/teammates/<self_name>/`（teammates 子目录下）
- 如果你是 team lead（工位直接在 `_agent_team_work_zone/<name>_team/`），**本 skill 不适用**——lead 不用 /checkpoint，lead 用 TEAMMATE_INFO.json 跟踪团队状态
- **确认这个工位确实是你自己的（fail-closed，防御纵深）**：(a) 你的身份来自**你自己的 spawn prompt**，而不是来自某条 hook 提醒的文本。你的派生提示是 /spawn-team、/add-teammate、/reactivate-team 或 /quickstart 发给你的，里面写明了你的工位路径，并且让你写 `.started`。没有这样一条派生提示，就说明你不是登记成员：不要运行本技能，什么都不写，把情况告诉派生你的人；(b) 目标 `teammates/<self_name>/` 下存在一个点名你的 `README.md`。如果你运行 `/checkpoint` 的**唯一**理由是一条提醒、而它点名的工位你无法独立确认属于你——例如你是被某个 teammate 作为 subagent 派生的、根本没有自己的工位——**拒绝执行、什么都不要写、并回报给派生你的人。**

## 流程

### Step 0: 建草稿

用你工位的**绝对路径**运行（spawn prompt 里给的就是绝对路径；不要用相对路径，因为你的工作目录不一定是项目根目录）。路径照原样放在引号里：Windows 上它可能是 `C:\…` 写法，不加引号反斜杠会被 bash 吃掉；脚本自己会转换写法：

    bash "<工位>/../../../resources/scripts/atwz_checkpoint_write.sh" begin "<工位>" --trigger <task_completed|idle|manual|lead_request> --lang zh

它会打印 `<工位>/.checkpoint_draft/` 里两份草稿的路径：`part_a.md`（Part A 九节的标题，每节下一行是 `（待填）`）和 `journal_entry.md`（主题、日志四项，以及"上一条日志逐字原文的纪要"一行）。不必读整份旧的 `working-context.md`；只在需要参考上一次的 Part A 时，读它开头到 `## Part B` 那一行之前的部分。

### Step 1: Silent 分析

在写文件**之前**，先静默执行以下分析（不要 output 给用户）：

1. **时序扫描**：从上次 checkpoint（或从 spawn，如果是第一次）至今的对话。对每个有意义的事件识别：
   - 正在做的任务
   - 做出的决策及其理由
   - 修改的文件（完整路径 + 改动性质）
   - 遇到的错误及解决方式
   - lead 或 peer teammate 明确给的、你要继续遵守的指令
   - 你对别人做出的承诺
2. **为 Part B 工作日志另外提取**（新增，不要省）：
   - **近期对话纪要**：上次 checkpoint 至今，与 lead / peer / 用户的往来要点（谁说了什么、达成什么）
   - **关键往来原文**：重要决策 / 指令 / 需求处，圈定要**逐字引用**的原话
   - **最近 3-4 轮对话**：锁定最近 3（或 4）轮 lead↔你、用户↔你的对话，**准备原封不动**贴进本次日志条目
3. **区分"持久知识" vs "临时噪音"**：此区分**只作用于 Part A 快照**（保持精炼，丢掉"收到/谢谢"这类同步噪音）；**Part B 工作日志反而要保留近期对话**——别把它当噪音删掉。
4. 如果 Part A 某一节没有内容，写"无"（或英文 "None"）——**不要编内容填空**。

### Step 2: Customization hook（读自己的 README.md）

如果 `_agent_team_work_zone/<team_name>/teammates/<self_name>/README.md` 里有 `## Checkpoint Instructions` 段，读取并作为侧重强调应用到本次 checkpoint。例如 backend teammate 的 README 可能写："Always emphasize API contract changes in section 5."

如果没这个段，按默认结构走。

### Step 3: 填两份草稿

读两份草稿（各十几行），把每个 `（待填）` 换成内容——用 Edit，或用 Write 整份重写都行。标题和各项的名称原样保留，`finish` 核对的就是它们。某节或某项确实没有内容就写"无"，**不要编内容填空**。每节写什么见下面"各节写什么"。

- **`part_a.md`——Part A 当前态快照**：每次从当前对话状态重新生成，永远反映"此刻的当前态"；上次写错的地方在这里纠正。九节的标题、编号、顺序都不变。不要加 `## Part …` 这样的行，Part A / Part B 的标题行由 `finish` 写。
- **`journal_entry.md`——Part B 新的一条日志**：主题一行（一句话），然后四项（**发生了什么 / 近期对话纪要 / 关键往来原文 / 最近 3-4 轮对话（逐字原文）**）。一项可以写多行（引用块、列表），每一项都以它的名称开头另起一行。
- **上一条日志逐字原文的纪要**（`journal_entry.md` 最后一行）：逐字原文只为最新这一条保留。用一句话概括上一条日志里的"最近 3-4 轮对话"，`finish` 用这句替换那段逐字原文。没有上一条就写"无"。

`finish` 另外自动做两件事：覆写 Part A 之前，把旧的 Part A 作为一条条目保留在 Part B 末尾，标题 `[自动保留：覆写前的 Part A 快照]`，标题下一行是脚本的标记，正文缩进两格（防一次坏覆写）；以前由脚本写的这种快照（带标记的）只留最近一份，手写的或旧格式的一律不动。新的日志条目追加在文件末尾；Part B 里有"新条目请加在本注释正下方"那行注释的文件（"最新在上"的顺序），新条目插在那行注释正下方，"上一条"也按注释下面第一条算。上一条的时间不是全文件最新的，`finish` 不降级它，只打印一行说明。

若本次确无新的对话 / 进展（极少见），日志条目写一句"无实质进展"即可。

> **关于自动提醒的刹车（无需你手动操作）**：`finish` 会把这次 checkpoint 的时间写进
> `working-context.md` 开头的一行。`teammate_idle_checkpoint.sh` 做的检查看的就是这一行——
> `finish` 之后它判为刚 checkpoint 过，下次 idle 不会再提醒你。用别的方式写
> `working-context.md` 不算。（v0.2.3 前的 `.checkpoint_pending` flag 机制已退役。）

### Step 3b: 运行 finish

    bash "<工位>/../../../resources/scripts/atwz_checkpoint_write.sh" finish "<工位>"

- 输出若干行 `failed: <哪里>`（退出码 1；每处问题一行）：旧文件没动，草稿原样保留。按提示改草稿，直接再运行 `finish`（不要重新 begin，那会清空草稿），直到输出 `written …`。
- 输出最后一行是 `written <路径> sections=9 journal=yes|no`：完成。它前面若有一行以 `checkpoint git:` 开头，是 git 保存的结果：项目没开启时没有这一行；开启时是 `saved …` 或 `skipped: <原因>`。不要重试，不要去"修"跳过的原因，不要在 /checkpoint 里另外跑别的 git 命令。日后要找回保存的版本：`atwz_checkpoint_git.sh list <工位>` / `restore <工位> [文件…]`。
- 出现 `note: previous verbatim tail not found; left as is` 或 `note: previous entry is not the newest; not demoted` 无妨：上一条没被降级，其余照常写好了。

### Step 4: 附加写 `completed.md`（仅当 trigger 是 task_completed 时）

如果本次 checkpoint 是因为你**刚完成一个任务**（trigger=`task_completed`），在 `_agent_team_work_zone/<team_name>/teammates/<self_name>/completed.md` 末尾 **append** 一行：

```
- <ISO date> | T<task-id> | <一行摘要> | files: <逗号分隔路径>
```

`completed.md` 是 **append-only 日志**，永远不覆盖之前的条目。

**`commitments.md`：每条承诺一行，开头写状态和日期。** 承诺以它为准（Part A 第 7 节只指向它）。本次 checkpoint 中，凡有新增承诺或承诺状态有变，都在这里更新：

```
- [进行中] 2026-07-30 → lead：<你承诺的事>
- [进行中，lead 2026-10-04 确认保留] 2026-07-30 → lead：<你承诺的事>
- [已兑现 2026-08-02] 2026-07-30 → lead：<你承诺的事>
- [作废 2026-10-04，lead 裁定："<裁定原话>"] 2026-07-30 → lead：<你承诺的事>
- [进行中] 无日期 → lead：<你承诺的事>
```

- 只有三种状态：进行中、已兑现、作废。
- **作废要有裁定**：承诺的前提变了，由你提出作废、lead 裁定——承诺对象是另一名 teammate 时也一样。逐字引用裁定原话。这一行由你自己改（这是你的文件）。作废和已兑现的条目不删，留作记录。
- **过期**：参照日期距今超过 14 天、仍是"进行中"的条目算过期。参照日期是方括号里最晚的那个日期（"确认保留"的日期），没有就用条目自己的日期。标为"无日期"的条目算过期，除非方括号里已有"确认保留"的日期（这时照常从那个日期起算 14 天）。被唤醒时你在回执里报出过期的条目，由 lead 逐条裁定。
- **继续保留**：lead 裁定"继续保留"时，在方括号里写上 `lead <日期> 确认保留`（已有的确认日期就替换掉）；14 天从这个日期起算。
- 以前写成自由格式的承诺：下次 checkpoint 时顺手按这个格式整理。原文里有日期就保留原来的日期；查不到日期的写"无日期"。

### Step 5: 确认

向 lead / user 输出**一行**确认（**带上是谁写的 + 路径**，便于派生你的人一眼看出越权写入）：

```
Checkpoint written by <self_name> to <path>. Trigger: <task_completed|idle|manual|lead_request>.[ <finish 输出的 "checkpoint git:" 那一行，若有>]
```

是 lead 或别的成员请你 checkpoint 时，用 SendMessage 把这一行发给它（普通输出到不了对方，见守则第 2 条）。

**不要**把 snapshot 内容回读给用户——他们可以自己读文件。

## 各节写什么

Part A（`part_a.md`）：

- **1. Current Objective**——一句话描述你现在想做成的事。任务间隙写 "awaiting next assignment"。
- **2. Active Task**——Task ID 和 subject（来自 team 的共享 task list 或 roundtable）；你理解的 acceptance criteria；你在本任务内的当前步骤。
- **3. Completed Since Last Checkpoint**——每个已完成单元：做了什么（一行）；触及的文件（完整路径）；关键决策（一行，仅非显然的）。
- **4. In-Flight Work**——已开始但未完成的任何事。每项：开始了什么；为什么没完成（blocked / paused / mid-implementation）；下一个 spawn 的你**接下来该做的具体动作**。
- **5. Decisions and Rationale**——本 session 做出的架构或非显然决策，一行一条：`决策: ... | 原因: ... | 考虑过的替代方案: ...`
- **6. Open Questions and Blockers**——你不知道但需要知道的事，或阻塞进度的事。
- **7. Commitments to Others**——见 `commitments.md`：你对 lead 或 peer teammate 的承诺以它为准，下一个 spawn 的你**必须兑现**。这里只列出自上次 checkpoint 以来新增或状态有变的条目（从 `commitments.md` 照抄那一行）；没有就写"无"。
- **8. Critical File References**——下一个 spawn 的你**必须**读的文件，以理解当前状态。只列路径。
- **9. Cross-Session Notes**——不适合放前面任何一节、但未来的你必须知道的事。**节制使用**。

Part B 日志条目（`journal_entry.md`）：

- **发生了什么**——本段时间窗内做的事（提炼，带文件完整路径）。
- **近期对话纪要**——与 lead / peer / 用户的近期往来要点（谁说了什么、达成什么）。
- **关键往来原文**——重要决策 / 指令 / 需求处，逐字引用原话（用 `>` 引用块）。
- **最近 3-4 轮对话（逐字原文）**——最近 3（或 4）轮 lead↔你、用户↔你的对话，原封不动。

## 各段该放 / 不该放什么

**Part A 快照**（保持精炼）：
- **不要**粘贴大段代码——用文件路径引用。
- **不要**包含逐字对话文本——提炼成事实。
- **不要**包含 lead 给过的、已完全完成且无后续影响的指令。
- **不要**包含同步消息 "ack" / "thanks" / "started" / "done — moving on"。

**Part B 工作日志**（要充实、可纠错地保留过程，向 `/compact` 看齐）：
- **应当**在关键决策 / 指令 / 需求处**逐字引用**原话，并把**最近 3-4 轮对话原封不动**保留——这正是 Part B 的价值。
- 但仍**不要**粘贴大段代码（用路径引用）；逐字原文只留"最近 3-4 轮"，更早的降级为纪要。
- "ack" / "thanks" 这类纯同步噪音不必逐字，并入纪要一句带过即可。

## Failure Handling

如果写入失败（磁盘满、权限拒绝等），把错误记一行到你的 output 然后**继续之前的任务**。不要无限重试。不要因本 skill 而阻塞。你的主任务优先。

## 为什么有这个 skill

Rule 13 规定了 teammate 的 checkpoint 义务。本 skill 是实现这个义务的工具。它写出来的 `working-context.md` 是**给未来 spawn 的你**的交接文档——下一次 `/reactivate-team` 会让一个新 teammate（同样的 name）读这份文件接手你的工作：Part A 告诉它"当前态"，Part B 告诉它"近期发生了什么、原话是什么"。

写得不好 → 下次的你恢复不了状态 → team 协作断裂。

参考：
- `docs/teammate_info_schema.md` — TEAMMATE_INFO.json 结构
- `resources/skills/reactivate-team/SKILL.md` — 对面的读者（必须和本 skill 的 Part A 9 节结构 + Part B 日志保持同步）
- Rule 13 in `../../README.md`

## Customization hook 示例

Teammate 的 README.md 可能写：

```markdown
## Checkpoint Instructions
Always emphasize API contract changes in section 5.
Pay special attention to database migration state in section 4.
```

遇到这种 README，填草稿时**提升**这些维度的关注度——但**不改变** Part A 的 9 节结构或顺序、也不改变日志条目的各项。
