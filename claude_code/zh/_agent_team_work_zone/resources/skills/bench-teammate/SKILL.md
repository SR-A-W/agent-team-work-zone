---
name: bench-teammate
description: >
  把某个 teammate 临时下线（benched）：让它做最终 checkpoint、关闭其 session（之后重启时不会被无参 /reactivate-team 唤醒），
  但**保留全量档案 + 工位 + 文档**，并在 TEAMMATE_INFO.json 里把 status 置为 benched。
  与 /remove-teammate（永久下岗）不同——benched 语义是"还会回来"，日后用
  `/reactivate-team <name>` 单独唤回。Team lead 自主调用（用户同意后）。只在 team lead 上下文有效。
disable-model-invocation: false
allowed-tools: Read Write Edit Glob Grep Bash ToolSearch TaskStop
---

# `/bench-teammate` — 把某个 teammate 临时下线（benched）

## 何时用

Claude Code 对成员数没有硬上限，空闲的成员本身也不花用量。当某个 teammate **当前阶段用不上**时，把它 bench 掉，省下两样：重启后无参 `/reactivate-team` 不会唤醒它（每唤醒一人，恢复至少约花 7–8 万 token）；它也不再收到空闲检查提醒。工位、文档、档案全部保留，日后随时单独唤回。

- **bench vs remove**：`/remove-teammate` = 永久下岗（移入 `offboarded_teammates`、精简档案、语义"任务完成不再回来"）；`/bench-teammate` = 临时下线（**留在** `active_teammates`、`status=benched`、全量档案、语义"还会回来"）。
- **唤回是 lead 的常驻判断**（见 README 工作守则）：任何时候（尤其派活 / 开始某任务前）发现需要某个 benched 专长，向用户提议、经同意后用 `/reactivate-team <name>` 唤回。
- **状态表对用户黑箱**：bench / 唤回的状态字段由 lead 维护，用户只在"提议—同意"层面参与。

## 身份前置检查

**先从对话 context 推断**：你应该已经知道自己是 team lead（工位以 `_team` 结尾、含 `roundtable/` 和 `TEAMMATE_INFO.json`）。**无法推断时**按 `/evaluate-team` 的检查逻辑。若不是 team lead → **立即停止**并告知用户本 skill 只能在 team lead 上下文使用。

## Step 1: 确定要 bench 的 teammate + 校验

从用户描述确定昵称 `<name>`。读 `_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json`，校验：

- `<name>` 在 `active_teammates` 且 `status ∈ {active, idle}` → 可 bench
- 若 `status` 已是 `benched` → 告知用户"它已是 benched，无需重复"，退出
- 若不在 `active_teammates`（可能已 offboarded）→ 告知用户，退出

向用户确认（并问下线原因，写入 `bench_reason`）：

```
你想把 <name> 临时下线（benched）吗？

它的手头任务：
- <列出 roundtable 中 to: <SELF>_team/<name> 的 OPEN/IN_PROGRESS，以及 from 它的 IN_PROGRESS>

下线时我会：
1. 要求它做**最终 checkpoint**（写 working-context.md 的 Part A 快照 + Part B 工作日志）
2. 关闭它的 session；之后重启时，无参 `/reactivate-team` 不会唤醒它，它也不再收到空闲检查提醒
3. 保留它的工位/文档/档案原封不动
4. TEAMMATE_INFO.json：status → benched，记录 benched_at + 原因（**仍留在 active_teammates**）

它手头未完成的工作会随工位保留，唤回后由它自己接着做；如果**现在就有人等它的产出**，你可能需要先把那几项重派——要我列出来供你决定吗？

下线原因（一句话）？确认下线吗？
```

等用户明确同意 + 给出原因。

> **例外：由 `/remote-collab` 调用时**（stop 第 3 步，或查看成员请求定期重新派生）不再问用户：用户开始协作、或说"停止协作"时已经同意。stop 时原因写"remote-collab 停止协作"，重新派生时写"remote-collab 定期重新派生"。第 2、3 步照常做，只有一处不同：给查看成员的最终 checkpoint 请求改为只写 Part A（见 Step 2）。

> **手头任务**：benched 的前提是"还会回来"，所以未完成工作**默认随工位保留**、不强制交接（唤回后接着做）。仅当确有他人**当下**阻塞在它的产出上时，才按 `/remove-teammate` Phase 2 的方式把那几项重派——否则不动。

## Step 2: 强制最终 checkpoint（Rule 1 + Rule 13）

**最终 checkpoint 必须由该 teammate 自己完成**（rule #1 低耦合，lead 不能替它写工位文件）。分两种情况：

**(A) teammate 当前存活**（本 session ping 有 SendMessage 回执）：通过 SendMessage 要求它先 checkpoint：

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

等它回执 "Checkpoint written." 再进入 Step 3。

> **/remote-collab 的查看成员**（`<slug>-remotewatch`）：上面那段请求里的 "Part A snapshot AND a Part B journal entry" 改为 "Part A only (as in your minimal checkpoint: atwz_checkpoint_write.sh begin … --no-journal, then finish); do not add a Part B entry"。它每查看 12 轮（默认 30 分钟间隔约 6 小时）就会被重新派生一次，每次都写 Part B 的话，工位文件会越来越长，叫回时都要读进来。它收到这个请求时，会先按 ID 删掉自己的定时任务、再删掉工位里的 `loop_job`（重新派生的查看成员从第 1 轮开始计数），然后做 checkpoint（规则在它的 watcher_rules.md 里）。

**(B) teammate 已死**（session 重启后从未在本 session 唤醒、或卡死无响应）：无法做新 checkpoint → 沿用它磁盘上的上次 checkpoint，直接进入 Step 3（无需关闭 session，因为它本就不在线）。向用户说明"它将以上次 checkpoint 的状态被标记 benched"。

## Step 3: 关闭 session（仅情况 A 需要）

收到 "Checkpoint written." 后，用 TaskStop 结束它的 session：`TaskStop`，`task_id` 填它的名字（例如 `<slug>-<角色>`）。TaskStop 可能是延后加载（deferred）的工具：工具列表里还没有它时，先用 ToolSearch 加载（查询 `select:TaskStop`）。不再发结构化的关闭请求（shutdown_request）：Claude Code 文档里没有这种消息，工具说明把它标为旧接口，而且没有给出逐字写法时，有的成员不会发结构化回执，会一直关不掉。

- **停掉之后，任何人都不要再给它的名字发 SendMessage**：给已停掉或已关闭的成员发消息，会把它带着原有的全部对话重新启动（Claude Code 2.1.316 实测，返回 "was not running; resumed it as an in-process teammate with N prior messages"）。对定期重新派生来说，这等于把本来要甩掉的过长上下文又带了回来。所以 TaskStop 之后紧接着做 Step 4（登记表）；要重新派生的，紧接着派生，派生前不要先 ping 它。
- TaskStop 报错（例如找不到这个名字）→ 退回结构化关闭请求，消息里必须附上对方回执的逐字写法（不附的话，Haiku 成员常常不知道结构化回执怎么发）：
  ```
  SendMessage(to="<名字>", message={"type": "shutdown_request", "reason": "Benched; your checkpoint is written. To accept, call SendMessage with to=\"team-lead\" and message={\"type\": \"shutdown_response\", \"request_id\": \"<the request_id you received>\", \"approve\": true}. The message must be that object, not text."})
  ```
  它仍回不了 → 告诉用户它的名字，请用户在界面里结束它。
- 结束后用原名重新派生不会得到 `-2` 后缀（多次实际使用；Claude Code 2.1.316 实测 Haiku 两次、Opus 一次）。
- 它建的定时任务随它的会话结束，不需要 lead 代删（2.1.316 实测，同进程成员；分窗格成员没测）。`/remote-collab` 的查看成员仍在 checkpoint 前自己按记下的 ID 删掉（见 Step 2），不依赖这一点。

> 关闭只是结束该 teammate 的 session。CC ≥2.1.178 下会话级 team 自动清理，**不再残留 ghost 条目**；日后 `/reactivate-team <name>` 唤回时直接 spawn 即可（无需任何 `TeamCreate`/`TeamDelete` 预处理——那两个工具已删除）。
>
> **不要**把它从 `TEAMMATE_INFO.json` 里硬删/当永久 remove 处理——bench 只是结束 session，档案与成员身份都保留。

## Step 4: 更新 TEAMMATE_INFO.json

路径：`_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json`。把 `<name>` 那条的 `status` 置为 `benched`，写入 `benched_at` + `bench_reason`，**保留在 `active_teammates` 数组、保留全部其它字段**。更新顶层 `updated_at`。

jq 示例（如果可用）——**带校验的原子写入**：`jq --arg` 自动转义（杜绝自由文本里的 ASCII 引号破坏 JSON）+ self-gen UTC 时间戳，写临时文件 → `jq empty` 解析校验 → 备份 `.bak` → 原子 `mv`；任一步失败即不落盘。**不要手写/手改 JSON**。
```bash
_root='<项目根>'; command -v cygpath >/dev/null 2>&1 && _root=$(cygpath -u -- "$_root"); [ -d "$_root/.claude/bin" ] && PATH="$_root/.claude/bin:$PATH"   # Windows 上用安装程序放的 jq.exe；<项目根> 填包含 _agent_team_work_zone/ 的目录的绝对路径，原样粘贴（反斜杠写法也可以）
name="<name>"
reason="<下线原因>"
ts="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
info=_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json
# 临时文件建在注册表旁边（mv 是原子的，也不与别人共用 /tmp 下的同名文件），并用 cp -p 先复制一份，让注册表保持原有的文件权限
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

**绝不**删除 / 改动它的工位目录 `teammates/<name>/`（working-context.md、completed.md、commitments.md、README.md、TODO.md 全部原样保留）。

## Step 5: 汇报完成

```
✅ <name> 已临时下线（benched）

- 最终 checkpoint: <已写 / 沿用上次（teammate 已死）>
- Session: <已关闭 / 本就不在线>
- 工位: 全部保留在 teammates/<name>/
- TEAMMATE_INFO.json: status → benched（仍在 active_teammates），原因: <reason>

当前在线 teammate: <剩余 active/idle 列表>
benched（临时下线）: <benched 列表>

需要时用 `/reactivate-team <name>` 单独唤回它。
```

## 注意事项

- **bench 是中性流程**，不带惩罚含义——只是阶段性休眠：重启时不花恢复它的开销，也不收空闲检查提醒。
- **最终 checkpoint 由 teammate 自己做**（Rule #1）：lead 不替写工位文件；teammate 已死则接受沿用上次 checkpoint。
- **工位/档案一律保留**——这正是 bench 与 remove 的核心区别。
- **默认不交接任务**：未完成工作随工位保留，唤回后续做；只有他人当下被阻塞时才重派那几项。
- **不要让用户接触状态字段**：bench / 唤回是 lead 维护的黑箱，用户只在对话层面同意。
- 关联：`/reactivate-team <name>`（唤回）、`/remove-teammate`（永久下岗）、`docs/teammate_info_schema.md`（benched 状态与字段）、Rule 13。
