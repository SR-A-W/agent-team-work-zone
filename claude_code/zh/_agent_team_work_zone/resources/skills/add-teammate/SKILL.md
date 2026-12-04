---
name: add-teammate
description: >
  在现有 team 中增加一个 teammate：走简化版 spawn-team 流程（只处理单人）。
  Team lead 可自主调用（用户自然语言同意后）。只在 team lead 上下文有效。
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Grep
---

# `/add-teammate` — 向现有 team 增加一个 teammate

## 身份前置检查

**先从对话 context 推断**：你应该已经知道自己是 team lead。**无法推断时**：
1. Glob `_agent_team_work_zone/*_team/`
2. 定位当前对话对应 team
3. 若不是 team lead → 立即停止警告

## Phase 1: 收集新 teammate 需求

向用户或从对话 context 收集：
- **为什么需要新 teammate**：现有 team 缺什么能力？
- **任务细节**：新 teammate 要做什么具体工作？
- **边界**：它可以碰什么、不可以碰什么？
- **与现有 teammate 的关系**：协作 / 接替 / 审阅？

## Phase 2: 选择角色来源

查阅：
- **通用 subagent** (`resources/agents/`)：tracker / investigator / reviewer / devil-advocate / git-repo-manager
- **角色原型** (`resources/role_archetypes/`)：9 个
- **本 team 的 Tier 2 存档** (`<SELF>_team/teammates/`)

**原则**：
- 优先用已有通用 subagent（不用定制，直接 spawn 时 by name 引用）
- 其次用角色原型（需填入项目特定细节）
- 最后才原创 inline persona 或新建 Tier 2

## Phase 3: 向用户展示提案

```
## 新 teammate 提案

- **name**: <slug>-<role>（**必须** `<slug>-<role>` 格式：slug = 本 team 工位名去 `_team`、单 token 无连字符；role 可含连字符。例 `architect-reviewer`。全局唯一）（这条格式只约束登记成员；不入登记表的临时成员用 `<slug>-tmp-<任务>`，不走本 skill。登记成员的 name 里不得出现 `-tmp-`，这一段保留给临时成员。）（登记成员：有工位、在登记表里；临时成员：传了 `name` 的 Agent 调用，没有工位、不在登记表里；子代理：不传 `name` 的调用。前两种在 Claude Code 里都叫 teammate。）
- **角色来源**: <subagent 名 / role_archetype 路径 / 原创>
- **模型**: <haiku / sonnet / opus / fable>（默认取本团队 `model_policy.json` 的 `member_model`，没有这个文件就用 sonnet；用户点名的优先；`fable` 只在用户点名时用，先提醒用户：成员会话用 Fable 可能要按量付费，那时会弹同意提示，5 分钟无人应答这一回合就作废，成员会卡住）
- **Plan-mode gating**: <YES / NO>
- **作用域**: <具体可碰的文件/目录>
- **禁区**: <不能碰的>
- **边界**: 只在项目根目录里写文件（守则第 7 条）
- **交付物**: <产出什么>
- **与现有 team 的协作**: <谁给它派活、它的产出给谁>

你同意加入这个 teammate 吗？
```

**按订阅的建议人数**：`model_policy.json` 有 `max_members`，且加上这个人后成员数超过它时，在提案里多说一句"按你的订阅，建议最多 <n> 名成员，人多了额度用得快"，请用户确认；用户确认就照做，不硬性拒绝。

等用户明确同意后进入 Phase 4。

## Phase 4: 创建 teammate 工位骨架 + 注册到 TEAMMATE_INFO.json

### 4a. 创建 teammate 工位目录 + 5 个骨架文件

路径：`_agent_team_work_zone/<SELF>_team/teammates/<teammate-name>/`

**先看工位是否已存在**（例如登记项删了、工位还在，现在又加回来）：先记下 `revived_count` 该写几（`revived_count` 只在成员工位下的 working-context.md 是一份真的 checkpoint 时才加 1；真的 checkpoint 指文件里有一行以 `_Last updated:` 开头（派生前建的骨架占位文件没有这一行）。所以工位里已有真的 checkpoint → 写 1，否则写 0），再做下面的事。工位已存在时，已有的文件一个都不覆盖，只创建缺的那几个——这样它原来的 checkpoint 和 README 里的角色定义都保留。

创建 5 个文件（Rule 13 规定的 teammate 自维护 5 文件）：

- **`README.md`** — 角色定义：写 Phase 3 里收集的昵称、模型、作用域、禁区、交付物、plan-mode gating 说明，以及（可选）一个空的 `## Checkpoint Instructions` 段位供后续定制；**并将 `resources/teammate_rules.md` 的完整内容（含 `<!-- TEAMMATE_RULES:START/END -->` 标记）追加到文件末尾**
- **`working-context.md`** — 初始占位：
  ```markdown
  # Working Context — <teammate-name>
  _Initialized at spawn. Run /checkpoint to populate._
  ```
- **`completed.md`** — 空文件（append-only 日志，由 /checkpoint 的 task_completed trigger 追加）
- **`TODO.md`** — 空文件
- **`commitments.md`** — 空文件

### 4b. Append 到 TEAMMATE_INFO.json

在 `_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json` 的 `active_teammates` 数组尾部追加一条（如果文件不存在，先按 schema v2 初始化 — 参见 `docs/teammate_info_schema.md`）：

```json
{
  "name": "<teammate-name>",
  "role_source": {
    "type": "archetype" | "subagent" | "tier2" | "inline",
    "path": "..." // 或 subagent_name 或 inline_description
  },
  "model": "<haiku|sonnet|opus|fable>",
  "plan_mode_gating": <true|false>,
  "scope": "<作用域简述>",
  "spawned_at": "<ISO8601 当前时间>",
  "revived_count": 0,   // 4a 开头记下的值：工位里已有真的 checkpoint 时写 1
  "status": "active"
}
```

同时更新顶层 `updated_at` 为当前时间。

jq 示例（如果可用）——**带校验的原子写入**：`jq --argjson` 自动转义（杜绝自由文本里的 ASCII 引号破坏 JSON）+ self-gen UTC 时间戳，写临时文件 → `jq empty` 解析校验 → 备份 `.bak` → 原子 `mv`；任一步失败即不落盘、保留原文件。**不要手写/手改 JSON**。
```bash
_root='<项目根>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # Windows 上用安装程序放的 jq.exe；<项目根> 填包含 _agent_team_work_zone/ 的目录的绝对路径，原样粘贴（反斜杠写法也可以）
info=_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json
# 临时文件建在注册表旁边（mv 是原子的，也不与别人共用 /tmp 下的同名文件），并用 cp -p 先复制一份，让注册表保持原有的文件权限
tmp="$(mktemp "$(dirname "$info")/.info.XXXXXX")" && cp -p "$info" "$tmp" \
  && jq --argjson entry '<json 对象>' --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
   '.active_teammates += [$entry] | .updated_at = $ts' \
   < "$info" > "$tmp" \
  && jq empty < "$tmp" \
  && cp "$info" "$info.bak" \
  && mv "$tmp" "$info" || rm -f "$tmp"
```

## Phase 5: 生成 add-teammate spawn prompt

> **把 `<project_root>` 换成绝对路径**——即直接包含 `_agent_team_work_zone/` 的那个目录的绝对路径——通常就是你自己的 session 启动时所在的目录。`git rev-parse --show-toplevel` 只能作参考：先确认 `_agent_team_work_zone/` 就在它下面再用，因为项目只是某个更大仓库的子目录时，它指向的是外层仓库。teammate 的工作目录不一定是项目根，相对路径可能失效。

```
我要向现有的 <SELF> team 增加一个新的 teammate：

<昵称>（模型：<model>）
新 teammate 的第 0 步——读任何文件之前，先记录"我已启动"：
date -u +%Y-%m-%dT%H:%M:%SZ > "<project_root>/_agent_team_work_zone/<SELF>_team/teammates/<昵称>/.started"
（lead 靠它区分"根本没启动"和"正在忙"。只在这里写，每次 spawn 写一次。写失败也继续，
但在就绪回执末尾加上 " .started write FAILED: <错误信息>"。）
角色定义：<引用或填入内容>
边界：只在 <project_root> 里写文件，临时文件最多放到 /tmp 或 Claude Code 给本会话的临时目录；要写到项目外或读用户没指名的项目外文件，先问 lead。
任务：<细节>
Plan-mode gating: <YES/NO + 批准标准>

你的工位在 <project_root>/_agent_team_work_zone/<SELF>_team/teammates/<昵称>/（README/working-context/
completed/TODO/commitments 5 个文件已由 lead 初始化）。按 Rule 13 维护它：进入 idle 前、
收到 checkpoint 提醒时、任务完成后调用 /checkpoint 更新 working-context.md。
[仅当 4a 开头发现工位里已有真的 checkpoint 时加这一句：你的工位里已有上一次的 checkpoint。开始前先读 working-context.md：Part A 全读，Part B 读最近的条目。Part B 如果写着较早的条目已经移到 working-context.archive.md，现在不要读那个文件；只有需要查以前的某个决定时，再按日期去找。]

它的产出写到 <project_root>/_agent_team_work_zone/<SELF>_team/roundtable/，和其他 teammate 通过 mailbox 协作；给 lead 发消息用 SendMessage，收件人写 `team-lead`。

规则变更：若 <project_root>/_agent_team_work_zone/<SELF>_team/RULES_LEDGER.md 存在，读它；把 id 尚未出现在你 README「## Team rule changes」一节里的规则都记进去（该节建在 <!-- TEAMMATE_RULES:START --> 那一行正上方；若你的 README 里没有这一行，就把这一节放在 README 末尾；不要写在该块里面或下面），并在回执行末尾加上 " ACK <id>, <id>…"（或 " Rules: up to date"）。

就绪回执：准备好后，新 teammate 用 SendMessage 工具给 lead（收件人写 `team-lead`）发恰好一行：
"Ready. Model: <model name>, ID: <model ID>"——模型名和 ID 按其系统提示原文照抄，
系统提示里没写就写 "Model: not stated"（不要猜）。读文件时用 Read 工具读到结尾（看到只显示了
文件一部分的提示，就按提示给的 offset 接着读）；只有确实没能读完的文件，才在回执末尾加 " Unread: <文件>"。
工位里的骨架文件很小，读完即可，不要把它们报成 Unread。
（普通回复到不了 lead。）

请 spawn 这个新 teammate 加入现有 team。
```

## Phase 6: 更新 team_recipes/

**不新建 recipe 文件**（那是 /spawn-team 的事）。而是：
- 找到最近的 recipe（`<SELF>_team/team_recipes/` 下按时间倒序第一个）
- 在其末尾追加一段 "Amendment"：

```markdown
---

## Amendment — YYYY-MM-DD HH:MM — add-teammate

### 新增 teammate
<Phase 3 的提案内容>

### 原因
<Phase 1 收集的需求>

### Spawn Prompt
<Phase 4 生成的 prompt>
```

这样后续 `/evaluate-team` 或下次 `/spawn-team` 能看到完整 team 演化历史。

## Phase 7: 发送 spawn prompt

在下一条消息把 Phase 5 的 prompt 发出，Claude Code 内置机制识别并 spawn。用 Agent 工具派生时，`model` 传提案里的模型；不传 `effort`（它对成员不起作用，成员的思考强度跟着 lead）。

```
✅ teammate 工位骨架已创建（5 文件）
✅ TEAMMATE_INFO.json 已追加新条目
✅ team_recipes/<latest>.md 已追加 Amendment
下一步发送 spawn prompt 给 Claude Code agent-team 机制
```

**spawn 之后——回执（处理方式同 `/spawn-team` 6e）**：本次 spawn 时间即你在 spawn **之前**立刻记下的时间，精确到秒（例如 `date -u +%s`；与 `.started` 的 mtime `stat -c %Y` 比较）；等待 `Ready. Model: <name>, ID: <id>`。
- **模型核对**：把 ID 写进新条目的 `model_resolved`（可选字段；按 4b 的带校验 jq 写入，在匹配条目上加 `| .model_resolved = $mid`）。与登记表 `model` 及 README 的模型行比对（别名 `haiku`/`sonnet`/`opus`/`fable` 只要 ID 包含它即一致；具体 ID 须完全相等）；不一致就向用户**标出**，两边都不改。`Model: not stated` → 不写该字段，汇报"模型未确认"。这是交叉核对，不是保证。
- **约 10 分钟仍无回执**：(1) 尽力而为的 tmux 读屏（Windows 上没有 tmux，跳过这一项）（在 `~/.claude/teams/<当前 session 级 team>/config.json` 找 `tmuxPaneId` → `tmux capture-pane -p -t <id>`；这些是 Claude Code 内部实现——任何一步失败都跳到 (2)，查找失败绝不当作证据）；屏上是确认界面 → 请用户到那里确认。(2) `teammates/<name>/.started` 不存在或早于本次 spawn 时间 → 根本没启动（或第 0 步写文件失败）；晚于但没回执 → 已在工作（消息只在它的回合结束时送达），继续等或查它的产物。(3) 把可能原因告诉用户；**绝不自动重派**。完整流程见 `/reactivate-team` Step 3.3。

## 注意事项

- **不重复组建整个 team**：只加一个人，现有 team 保持
- **继承团队规范**：新 teammate 的 spawn prompt 里要明确写让它把产出写到 `<SELF>_team/roundtable/`
- **Amendment 不是新 recipe**：用追加而非新建，保持 team 演化历史清晰
- **5 人是建议，不是上限**：加上之后超过 5 人时，提醒用户一次：人越多，协调成本和用量越高。用户已经明确要加人的，照加；不要求先让别人下线，也不要说"到了上限"。按订阅的人数建议（上文 `max_members` 那条）照旧
