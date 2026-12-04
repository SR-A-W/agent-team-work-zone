---
name: spawn-team
description: >
  Team lead 组建 Claude Code agent team 的结构化流程。6 阶段：任务分解 → 阵容提案
  (从 role_archetypes 选) → plan-mode gating → 对抗性检查 → 用户确认 → 用 Agent
  工具（登记成员的 name 必须为 <slug>-<role>；权限模式继承 lead，不在 spawn 时单设）逐一 spawn 每个 teammate + 保存 team_recipe。Phase 5
  用户确认后直接 spawn，不再额外确认。Agent 可自主调用；若当前是扁平工位，会先引导
  /promote-to-team。
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Grep Bash Agent
mode: interactive
---

# `/spawn-team` — 结构化组建 Agent Team

本 skill 协助 **team lead** 把复杂任务拆解为 team 阵容，然后用 **Agent 工具**（带 `name` 参数）逐一 spawn 每个 teammate。

> ⚠️ **创建 teammate 与创建 subagent 的区别**：调用 Agent 工具时**必须传 `name` 参数**才能创建真正的 teammate（加入当前会话级 team、可互发消息）。带 `name` 的调用总会建出 Claude Code teammate；本 skill 建的是**登记成员**，所以 `name` 必须为 `<slug>-<role>`，并且要有工位和登记项。只要一次性结果时不传 `name`，见 README 守则 12。（登记成员：有工位、在登记表里；临时成员：传了 `name` 的 Agent 调用，没有工位、不在登记表里；子代理：不传 `name` 的调用。前两种在 Claude Code 里都叫 teammate。）`name` **必须形如 `<slug>-<role>` 且全局唯一**（见 Phase 3 命名规范）。
>
> **关于 `team_name`（CC ≥2.1.178）**：**不要再传 `team_name`**——该参数已被忽略。每个 session 启动时自动创建唯一会话级 team，`Agent(name=…)` 自动把 teammate 并入它；teammate 退出时自动清理。

> **快速模式**：参数以 `--quick` 开头时，是 /quickstart 在调用本技能。先读本文末尾的「## 快速模式（只由 /quickstart 使用）」，按那一节执行。

> **mode 字段**：当前只支持 `interactive`。未来会加 `autonomous` 模式配合 `/loop` 实现端到端自动化，届时由更高阶模型驱动。

---

## 身份前置检查

**先从对话 context 推断**：如果你已经清楚自己是 team lead 还是扁平工位，直接使用该信息。

**无法推断时**才落地检查：
1. 定位当前对话对应的工位目录
2. 检查目录名是否以 `_team` 结尾 **AND** 存在 `roundtable/` 子目录

### 当前是扁平工位
**不直接执行 spawn-team 流程**，而是：
1. 向用户说明："我当前是扁平工位，需要先升级为 team lead 才能组建 team"
2. 询问用户："我建议运行 `/promote-to-team` 先升级，然后我们再回来 `/spawn-team`。你同意吗？"
3. 等待用户自然语言同意后，agent 自主调用 `/promote-to-team`
4. 升级完成后，回到本流程的 Phase 1

### 当前是 team lead
直接进入 Phase 1。

---

## Phase 1: 任务上下文收集

从对话 context 中提取用户给的任务描述。如果信息不完整，向用户补问：

- **目标**：这次任务要达成什么？成功标准是什么？
- **输入**：有哪些现成的文件/数据/代码/前期成果可以用？
- **输出**：最终产物是什么形式？写到哪里？
- **时间**：有 deadline 吗？是一次性任务还是长跑？
- **约束**：什么东西不能动？什么规则必须遵守？
- **风险**：你最担心哪个环节会翻车？

把回答整理成一个结构化任务描述，作为 Phase 2 的输入。

## Phase 2: 任务分解

将任务拆分成**可并行或有先后的子工作项**。对每个子项标注：

- **类型**：写代码 / 写配置 / 环境配置 / 容器构建 / 分析 / 调研 / 评审 / 对抗性质疑 / 结果汇总
- **依赖**：依赖哪些其他子项先完成
- **并行性**：和哪些子项可以同时跑
- **预估 context 消耗**（lead 的判断）：多 / 中 / 少

**关键原则**（rule 12）：lead 自己不做动手工作。所有动手的子项都要交给 teammate。

## Phase 3: 阵容提案

查阅以下资源：
- **通用 subagent**（`resources/agents/`）：tracker、investigator、reviewer、devil-advocate、git-repo-manager
- **角色原型**（`resources/role_archetypes/`）：coding (3) + config (2) + infra (2) + analysis (2)
- **本 team 已有的自定义 teammate**（`<SELF>_team/teammates/*.md`）：Tier 2 存档

根据 Phase 2 的分解结果，**建议组成 3~5 人的 team**（快速模式下下限为 2 人）。可以超过 5 人：Claude Code 对成员数没有硬上限，只是人越多，协调成本和用量越高；超过时在提案里向用户说明一次即可，不要拒绝，也不要求先让别人下线。按订阅的建议人数（下文 `max_members` 那条）照旧。

**按订阅的建议人数**：`model_policy.json` 有 `max_members` 时，阵容（含已有成员）超过它，就在 Phase 5 向用户说明"按你的订阅，建议最多 <n> 名成员，人多了额度用得快"，请用户确认；用户确认就照做，不硬性拒绝。

对每个 teammate 输出：
- **角色名**（`name`，**必须形如 `<slug>-<role>`、全局唯一**）：
  - `slug` = 本 team 工位名去掉 `_team` 后缀、**单 token**（不含 `-`/`_`）。例：team 工位 `architect_team` → slug `architect`。
  - `role` = 该 teammate 的职责短名，**可含连字符**。例 `reviewer`、`plan-a-author`。
  - 合起来：`architect-reviewer`、`architect-plan-a-author`。
  - 登记成员的 name 不得含 `-tmp-`：这一段保留给不入登记表的临时成员（`<slug>-tmp-<任务>`）。
  - ⚠️ 这条命名是 **load-bearing**：idle checkpoint hook 靠 `${name%%-*}_team` 从 name 反推工位（slug 必须是无连字符的单 token，hook 才能正确切出）。旧式昵称（`Fixer`、`Tracker`）只对**存量** teammate 容忍，**新 spawn 一律用 `<slug>-<role>`**。
- **角色来源**：
  - 引用通用 subagent（Claude Code 自动加载，直接 spawn 时指定 name）
  - 引用角色原型（需把原型 markdown 内容填入 spawn prompt，补入项目特定细节）
  - 引用 team Tier 2 存档
  - 完全原创的 inline persona
- **模型选择**：默认读本团队的 `<SELF>_team/model_policy.json` 的 `member_model`；没有这个文件（老团队）就用 `sonnet`。可选值：`haiku`（快/便宜，适合机械的轮询、小修改）/ `sonnet`（适合大多数编码/评审）/ `opus`（贵，适合需要深度推理的架构设计）/ `fable`（只在用户点名时用；先提醒用户：成员会话用 Fable 可能要按量付费，那时会弹同意提示，5 分钟无人应答这一回合就作废，成员会卡住）。用户在对话里点名的永远优先。**不传 `effort`**：它对成员不起作用，成员的思考强度跟着 lead 当前的会话
- **plan-mode gating**：YES 则 teammate 进入 read-only plan mode 先提方案待 lead approve 再实施；NO 则直接执行
- **作用域**：具体可以碰哪些文件/目录（默认都在项目根目录内，见守则第 7 条）；**禁区**列表
- **交付物**：这个 teammate 结束时要产出什么（代码 / 报告 / 配置 / 测试结果 ...）

### Plan-mode gating 的决策原则
- 需要修改核心文件或多文件 refactor → **YES**
- 结果会影响其他 teammate 的工作 → **YES**
- 单文件局部修改、测试脚本、只读分析 → NO
- 对抗性审阅（devil-advocate / reviewer）→ NO（本来就是只读）

## Phase 4: 对抗性检查（可选但推荐）

如果任务**复杂且方向不明**（例如没有现成 baseline、结果反常的调研、架构抉择），建议：

- 在 team 中加一个 **devil-advocate** teammate，明确指令是"找漏洞、质疑方案、列失败路径，但**不否决**——暴露盲点后决策权回 lead"
- 对于需要"竞争假设"的调研，可以开 2-3 个 investigator teammate 各自持不同初始假设，让它们互相挑战（**注意：这会显著增加 token 消耗**）

如果任务**路径清晰**（例如"把这个模型的 forward 重写成支持 flash-attn"），**不加** devil-advocate，直接进入 Phase 5。

## Phase 5: 向用户展示阵容 + 收集反馈

把完整提案展示给用户：

```
# Team 提案 — <任务简述>

## 任务分解
1. [子项 A] - 依赖: 无, 可并行: B
2. [子项 B] - 依赖: 无, 可并行: A
3. [子项 C] - 依赖: A, B
...

## 阵容 (N 人)

### Teammate 1: <昵称> — <来源: subagent_name / role_archetype/xxx.md>
- 模型: <model_policy.json 的成员模型，没有就 sonnet>
- Plan-mode gating: YES  (理由: ...)
- 作用域: ...
- 禁区: ...
- 交付物: ...

### Teammate 2: ...

...

## 执行流程
- 阶段 1 (并行): Teammate 1 + Teammate 2 开工
- 阶段 2 (串行): Teammate 1/2 完成后 → Teammate 3 接手
- 阶段 3 (审阅): Reviewer 审阅所有产出

你同意这个阵容吗？要调整什么（加/减 teammate、换模型、改作用域、换来源）？
```

**迭代**：根据用户反馈调整，直到用户明确同意。**不要假装用户同意**——守则 #11，有疑问必须问。

## Phase 6: Spawn Team + 保存 Recipe

### 6a. 为每个 teammate 准备 spawn prompt

对 Phase 5 最终阵容中的每个 teammate，单独准备一段 `prompt` 字符串，包含：

> **把 `<project_root>` 换成绝对路径**——即直接包含 `_agent_team_work_zone/` 的那个目录的绝对路径——通常就是你自己的 session 启动时所在的目录。`git rev-parse --show-toplevel` 只能作参考：先确认 `_agent_team_work_zone/` 就在它下面再用，因为项目只是某个更大仓库的子目录时，它指向的是外层仓库。teammate 的工作目录不一定是项目根，它的 Bash 里也没有 `CLAUDE_PROJECT_DIR`，相对路径可能失效（`.started` 会写失败而无人察觉）。

```
你是 <昵称>，<team_name> 的 teammate。

## 第 0 步——读任何文件之前
先记录"我已启动"：
date -u +%Y-%m-%dT%H:%M:%SZ > "<project_root>/_agent_team_work_zone/<SELF>_team/teammates/<昵称>/.started"
（lead 靠它区分"根本没启动"和"正在忙"。这个文件只在这里写，每次 spawn 写一次。
写失败也继续往下做，但在就绪回执末尾加上 " .started write FAILED: <错误信息>"。）

## 角色定义
<角色原型内容 / 引用 subagent persona / 原创 inline persona>

## 当前任务
目标：<具体任务描述>
作用域：<可以操作的文件/目录>
禁区：<绝对不能动的文件/目录>
边界：只在 <project_root> 里写文件，临时文件最多放到 /tmp 或 Claude Code 给本会话的临时目录；要写到项目外或读用户没指名的项目外文件，先问 lead。
交付物：<完成时需要产出什么>
Plan-mode gating：<是/否；若是，说明批准标准>

## 协作方式
- 重要里程碑、完成通知、阻塞报告 → 写到 <project_root>/_agent_team_work_zone/<SELF>_team/roundtable/
  frontmatter 必须包含 kind 字段（TASK / DONE / ERR）
- 需要联系其他 teammate 或 lead → 通过 Claude Code 内置 mailbox（SendMessage）；给 lead 发消息时收件人写 `team-lead`

## 工位与持久化（Rule 13）
你的工位：<project_root>/_agent_team_work_zone/<SELF>_team/teammates/<昵称>/
lead 已初始化 5 个骨架文件（README / working-context.md / completed.md / TODO.md / commitments.md）。
进入 idle 前、收到 checkpoint 提醒时、任务完成后 → 调用 /checkpoint 更新 working-context.md。
这是你跨 session 恢复状态的唯一桥梁（Claude Code 不自动保留 teammate session）。
若你的工位 README 里有旧的完整守则区（标题匹配 `## 工作守则` 或 `## Work Rules`，且不在
<!-- TEAMMATE_RULES:START --> 标记内）：**先**把那个旧守则区原样（从该标题起，到下一个 `## `
同级标题之前、或文件末为止，连标题一起）复制到工位里的 README.md.teammate_rules.bak.<UTC 时间戳>
（时间戳用 `date -u +%Y%m%d%H%M%S`）——其中可能有你写在守则后面的自己的笔记；**再**用
<project_root>/_agent_team_work_zone/resources/teammate_rules.md 的内容替换掉那个旧守则区；否则，若你的工位
README 里没有 <!-- TEAMMATE_RULES:START --> 区块，从该文件复制该区块追加到你自己 README 末尾
（你只能改自己的文件）。

规则变更：若 <project_root>/_agent_team_work_zone/<SELF>_team/RULES_LEDGER.md 存在，读它；把 id 尚未出现在你 README「## Team rule changes」一节里的规则都记进去（该节建在 <!-- TEAMMATE_RULES:START --> 那一行正上方；若你的 README 里没有这一行，就把这一节放在 README 末尾；不要写在该块里面或下面），并在回执行末尾加上 " ACK <id>, <id>…"（或 " Rules: up to date"）。

## 就绪回执
以上完成后，用 SendMessage 工具给 lead（收件人写 `team-lead`）发恰好一行：
"Ready. Model: <model name>, ID: <model ID>"
模型名和 ID 按你系统提示里的原文照抄；系统提示里没写，就写 "Model: not stated"——不要猜。
若上面做了守则备份，在同一行末尾加上 " Rules healed; old section backed up to <备份文件>."
读文件时用 Read 工具读到结尾；看到只显示了文件一部分的提示，就按提示给的 offset 接着读。
只有确实没能读完的文件，才在同一行末尾加上 " Unread: <文件>"。你工位里的骨架文件很小，读完即可，不要把它们报成 Unread。
（普通回复到不了 lead——必须用 SendMessage。）
```

### 6b. 初始化每个 teammate 的工位骨架

对 Phase 5 最终版的每个 teammate，创建工位目录和 5 个骨架文件（Rule 13 规定的 teammate 自维护文件）：

路径：`_agent_team_work_zone/<SELF>_team/teammates/<teammate-name>/`

- **`README.md`** — 角色定义：写昵称、模型、角色来源、作用域、禁区、交付物、plan-mode gating 说明，以及（可选）空的 `## Checkpoint Instructions` 段位供后续定制；**并将 `resources/teammate_rules.md` 的完整内容（含 `<!-- TEAMMATE_RULES:START/END -->` 标记）追加到文件末尾**
- **`working-context.md`** — 初始占位：
  ```markdown
  # Working Context — <teammate-name>
  _Initialized at spawn. Run /checkpoint to populate._
  ```
- **`completed.md`** — 空文件（append-only 日志）
- **`TODO.md`** — 空文件
- **`commitments.md`** — 空文件

### 6c. 写入 / 更新 TEAMMATE_INFO.json

路径：`_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json`

如果文件已存在（team 之前运行过 spawn-team），**不覆写**；而是把新成员 append 进 `active_teammates`。如果是第一次 spawn-team 或文件不存在，按 schema v2 初始化（见 `docs/teammate_info_schema.md`）。

每个新 teammate 的条目：
```json
{
  "name": "<teammate-name>",
  "role_source": { "type": "...", "path": "..." },
  "model": "<haiku|sonnet|opus|fable>",
  "plan_mode_gating": <true|false>,
  "scope": "<作用域简述>",
  "spawned_at": "<ISO8601 当前时间>",
  "revived_count": 0,
  "status": "active"
}
```

同时更新顶层 `updated_at`。

> **带校验的原子写入**：无论是初始化还是 append，都用 `jq`（`--arg`/`--argjson` 自动转义，杜绝自由文本里的 ASCII 引号破坏 JSON）+ self-gen UTC 时间戳，写临时文件 → `jq empty` 解析校验 → 备份 `.bak` → 原子 `mv`；任一步失败即不落盘。**不要手写/手改 JSON**（会绕过转义）。例（append 一条 `$entry`）：
> ```bash
> _root='<项目根>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # Windows 上用安装程序放的 jq.exe；<项目根> 填包含 _agent_team_work_zone/ 的目录的绝对路径，原样粘贴（反斜杠写法也可以）
> info=_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json
> # 临时文件建在注册表旁边（mv 是原子的，也不与别人共用 /tmp 下的同名文件），并用 cp -p 先复制一份，让注册表保持原有的文件权限
> tmp="$(mktemp "$(dirname "$info")/.info.XXXXXX")" && cp -p "$info" "$tmp" \
>   && jq --argjson entry '<json 对象>' --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
>    '.active_teammates += [$entry] | .updated_at = $ts' \
>    < "$info" > "$tmp" \
>   && jq empty < "$tmp" && cp "$info" "$info.bak" && mv "$tmp" "$info" || rm -f "$tmp"
> ```

### 6d. 保存 team recipe 审计记录

将完整 spawn prompt + 任务上下文 + 阵容设计保存到：

```
_agent_team_work_zone/<SELF>_team/team_recipes/<YYYYMMDD_HHMM>_<slug>.md
```

格式：

```markdown
---
created: YYYY-MM-DD HH:MM
lead: <SELF>
task: <一句话任务摘要>
team_size: N
mode: interactive
---

# Team Recipe: <slug>

## 任务上下文
<Phase 1 的收集结果>

## 任务分解
<Phase 2 的结果>

## 阵容
<Phase 3 + Phase 5 的最终版>

## 对抗性检查
<Phase 4 是否加了 devil-advocate / 竞争假设，为什么>

## Spawn Prompts（每个 teammate 各一段）
<Phase 6a 为每个 teammate 准备的 prompt>

## 备注
<任何值得后续 team 复用的经验>
```

### 6e. 用 Agent 工具逐一 spawn 每个 teammate

Phase 5 的用户同意是最终授权——**不要再次询问**，直接开始 spawn。（快速模式下没有 Phase 5：用户输入了 /quickstart，就是授权。）

对每个 teammate 调用 Agent 工具：

```
Agent(
    description="Spawn <name>: <一句话角色描述>",
    subagent_type="<见下方选择规则>",
    model="<haiku|sonnet|opus|fable>",  # 来自 Phase 3 决策
    name="<slug>-<role>",         # ← 必须有，否则只是 subagent；须为 <slug>-<role>、与工位目录名一致
    prompt="<6a 中为该 teammate 准备的 prompt>"
)
```
> CC ≥2.1.178：**不传 `team_name`**（已被忽略）。teammate 由 `Agent(name=…)` 自动并入当前会话级 team。
> **也不传 `mode`**：teammate 的权限模式无法在 spawn 时单设，它**继承 lead 当时的权限模式**（详见下方「权限模式 vs teammateMode」）。

**subagent_type 选择规则**：
- `role_source.type == "subagent"` → `subagent_type = role_source.subagent_name`（如 `"tracker"`、`"reviewer"`）
- `role_source.type == "archetype"` / `"tier2"` / `"inline"` → `subagent_type = "general-purpose"`（角色通过 prompt 注入）

**spawn 顺序**：按执行依赖顺序——可并行的 teammate 可以同时在一条消息里发出多个 Agent 调用，有先后依赖的串行调用。

**回执（模型核对 + 不自动重派）**：在每次 Agent 调用**之前**立刻记下当前时间（"本次 spawn 时间"），精确到秒（例如 `date -u +%s`；与 `.started` 的 mtime `stat -c %Y` 比较），然后等每个 teammate 的 `Ready. Model: <name>, ID: <id>` 回执。
- **模型核对**：把 ID 写进该 teammate 条目的 `model_resolved`（可选字段；用与 6c 相同的带校验 jq 写入，加 `| .model_resolved = $mid`）。再与登记表 `model` 及 README 的模型行比对——别名（`haiku`/`sonnet`/`opus`/`fable`）只要 ID 包含它即一致，具体 ID 须完全相等。不一致就向用户**标出**，两边都不改。`Model: not stated` → 不写该字段，汇报"模型未确认"。这是交叉核对，不是保证（ID 是自报的）。回执若提到守则备份，告诉用户备份位置。 回执若带有 `ACK <id>`（例如 `ACK R-20261004-1`），把 RULES_LEDGER.md 里对应的行填上。
- **没读完的文件**：回执里带有 `Unread: <文件>` 时，先让该 teammate 把文件读完并确认，再给它派活。
- **约 10 分钟仍无回执**：(1) 尽力而为（Windows 上没有 tmux，跳过这一项）——若在 tmux 分屏中：在 `~/.claude/teams/<当前 session 级 team>/config.json` 里找它的 `tmuxPaneId`，再 `tmux capture-pane -p -t <id>` 读屏；这些是 Claude Code 内部实现，文件/字段不存在或读屏失败就跳到 (2)，查找失败绝不当作关于该 teammate 的证据；屏上是确认界面 → 请用户到那里确认。(2) 查看 `teammates/<name>/.started`：不存在或早于本次 spawn 时间 → 根本没启动（卡在确认/权限界面，或启动失败）——也可能是第 0 步写文件失败；晚于本次 spawn 时间但没回执 → 已在工作（消息只在它的回合结束时送达），继续等或查它的产物。(3) 一律先把可能原因告诉用户；**绝不自动重派**（第一个还活着时重派同名会得到 `<name>-2`）。完整流程见 `/reactivate-team` Step 3.3。

**spawn 完成后**输出简短确认：

```
✅ teammates/ 工位骨架已创建（N 个 teammate × 5 文件）
✅ TEAMMATE_INFO.json 已初始化/追加（N 个 active_teammates）
✅ team_recipes/<timestamp>_<slug>.md 已保存
✅ Team spawned: <昵称1>、<昵称2>... 已就位，等待第一条任务指令
✅ 回执：<name>: model ID <id | 未确认> [⚠ 与登记表/README 不一致：…]
```

---

## 终端 / tmux 相关（仅在 spawn 报 tmux 错、或想调显示/持久化方式时看）

> tmux **不是** agent team 的必需品——in-process 模式在任何终端都能跑完整 team 功能。Windows 上没有 tmux，只有 in-process 一种显示方式。本段仅在遇到下列报错、或你想改显示/持久化方式时才相关，正常 spawn 流程**无需理会**。

**两个 tmux spawn 报错的含义**（硬性版本/环境检查由 `bootstrap.sh` 负责，本 skill **不**自己跑检查）：
- `Failed to create teammate pane: size invalid` → 你在 tmux 内、但 tmux 版本太老（< 3.0）。升级 tmux ≥ 3.0（3.6a 实测 OK），或退出 tmux 改用 in-process。
- `Could not determine current tmux pane/window` → PATH 里的 tmux 与当前 session（`$TMUX` socket）的 tmux 不是同一个（多版本共存）。让 PATH 指向启动当前 session 的那个 tmux。
- 这两个错 **bootstrap 会在你进 tmux 后预先拦截并诊断**——看到就**重跑 bootstrap**，按它的指引修。

**权限模式 vs `teammateMode`（两个不同的东西，别混）**：

- **权限模式**（`default` / `acceptEdits` / `auto` / `plan` / `bypassPermissions`）：控制 teammate 要不要为工具调用弹权限确认。**teammate spawn 时继承 lead 当时的权限模式——官方明确 per-teammate 模式无法在 spawn 时设置**（`Agent(mode=…)` 对 teammate 权限模式无效）。要 teammate 起手即 **auto mode** → 让 **lead 自己处于 auto**（`Shift+Tab` 切，或在 `settings.json` 设 `permissions.defaultMode:"auto"`，则 lead 起手 auto、teammate 继承）；spawn 后只能逐个手动改。
- **`teammateMode`（`settings.json` 字段）**：只控制 teammate 在终端里**怎么显示**（分面板 vs in-process），与权限无关。

**`teammateMode`（显示方式，settings.json 字段）**：

| 值 | 行为 |
|---|---|
| `in-process` | 所有 teammate 在主终端，↑↓ 选 + Enter 查看/发消息；任何终端可用。**默认（自 CC v2.1.179）** |
| `auto` | 在 tmux session 内**或** iTerm2 里 → 分面板；否则回落 in-process |
| `tmux` | 启用分面板，自动探测用 tmux 还是 iTerm2 |
| `iterm2`（CC v2.1.186+）| 显式用 iTerm2 原生分面板（需 `it2` CLI） |

- `teammateMode` 是**用户级**设置（`~/.claude/settings.json`）；也可 `--teammate-mode` 单会话覆盖；分面板需 tmux 或 iTerm2。
- 想要分面板 → 用 `auto`（在 tmux/iTerm2 内）或 `tmux`；**idle 不隐藏**：每个 teammate 一个独立窗格，谁在干活、谁卡住、谁 idle 一目了然。
- 不想被拆窗格 → 用 `in-process`（任何终端可用，功能不打折）。**别手改 settings.json**——重跑 `bootstrap.sh` 的"显示模式选择"菜单（它写**全局** `~/.claude/settings.json`）。详见 `docs/user_manual.md` 的 tmux 部分。

---

## 快速模式（只由 /quickstart 使用）

/quickstart 用技能工具调用本技能，参数以 `--quick` 开头，后面是固定格式的答案：

```
--quick
team: <slug>_team
project_root: <项目根目录的绝对路径>
goal: <任务描述，或 none>
basis: <项目简介；项目类型、强弱、依据>
lineup:
- name: <slug>-<角色> | source: <inline | archetype:<原型路径> | subagent:<子代理名>> | model: <haiku|sonnet|opus> | role: <角色一句话> | scope: <范围> | forbidden: <禁区>
- …
```

缺任何一项 → 不向用户补问，停下，退回 /quickstart，由它报告失败。快速模式下不向用户提问，也不输出中间汇报。

**各步怎么做**：

| 本技能的步骤 | 快速模式下 |
|---|---|
| `## 身份前置检查` | 照做。其下 `### 当前是扁平工位` 在快速模式下不应走到；万一走到，停下，退回 /quickstart |
| `## Phase 1: 任务上下文收集` | 跳过补问，用传入的 `goal` |
| `## Phase 2: 任务分解` | 没有任务时只写"待派活"；有任务时照做，不向用户展示 |
| `## Phase 3: 阵容提案` | 用传入的 `lineup`；命名规则检查照做；人数下限为 2；`plan_mode_gating` 一律为 false；模型用传入的 `model`，不再读 `model_policy.json`；建议人数的说明不做（/quickstart 已按建议人数定阵容） |
| `## Phase 4: 对抗性检查（可选但推荐）` | 跳过 |
| `## Phase 5: 向用户展示阵容 + 收集反馈` | 跳过 |
| `### 6a. 为每个 teammate 准备 spawn prompt` | **照做，不能跳过**。`<project_root>` 用传入的值；"当前任务"一栏的目标写"暂无。发完就绪回执后等待 lead 派活，不要自己开始任何工作。" |
| `### 6b. 初始化每个 teammate 的工位骨架` | **照做，不能跳过** |
| `### 6c. 写入 / 更新 TEAMMATE_INFO.json` | **照做，不能跳过**。`role_source` 按 `source` 写：inline → `{"type": "inline", "inline_description": "<角色一句话>"}`；原型 → `{"type": "archetype", "path": "<原型路径>"}`；子代理 → `{"type": "subagent", "subagent_name": "<名字>"}` |
| `### 6d. 保存 team recipe 审计记录` | **照做，不能跳过**；多加一节"## /quickstart 推断依据"，写传入的 `basis` |
| `### 6e. 用 Agent 工具逐一 spawn 每个 teammate` | 授权：用户输入了 /quickstart，就是授权。所有成员在一条消息里并行派生。之后的回执处理（模型核对、`Unread:`、守则备份、约 10 分钟无回执）和最后的确认清单都**不在这里做**：派生发出后回到 /quickstart，由它等回执、处理这些，并在结束消息里统一告诉用户 |

改动本技能各步的标题时，要同时核对本节和 /quickstart、/onboard 的快速模式一节是否还对得上。

## 注意事项

- **Rule 12 贯穿全程**：lead 不做动手工作；复杂任务必须组建 team 而不是一个人扛
- **建议 3~5 人，不是上限**：Claude Code 不限制成员数；人多协调成本和用量都上升，超过 5 人向用户说明一次即可；按订阅的建议人数（`max_members`）那条照旧
- **对话是黑盒**：用户只用自然语言和 lead 交互，`/spawn-team` 被 agent 自主调起，用户不需要记命令
- **Team recipe 是可复用资产**：下次遇到类似任务，lead 可以先查 `team_recipes/` 找类似案例
- **Agent 工具必须带 `name`（`<slug>-<role>`）**：带 `name` 的调用总会建出 Claude Code teammate；本 skill 建的是登记成员，所以 `name` 必须为 `<slug>-<role>`，并且要有工位和登记项；只要一次性结果时不传 `name`，见 README 守则 12；`team_name` 在 CC ≥2.1.178 已被忽略、不要传。Phase 5 用户同意 = 最终授权，直接调用，不二次确认
- **`mode: interactive` 标注**：frontmatter 已留好位置，将来切到 `autonomous` 时扩展本文件的 Phase 7（启动 `/loop` + hook）
