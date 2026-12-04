---
name: prepare-restart
description: >
  用户要重启、升级或关掉会话之前，让每个在线成员 checkpoint 并核对落盘，全部确认后才告诉用户可以重启。
  只在 lead 会话里用。lead 自己调用：用户说要重启、升级、关机或关掉会话时，或会话里出现新版本提示、升级完成信息时。
disable-model-invocation: false
allowed-tools: Read Bash SendMessage ToolSearch CronCreate CronDelete ListAgents TaskStop
---

# `/prepare-restart` — 重启前检查

会话一结束，所有成员都随之结束；下次只能按它们磁盘上的 `working-context.md` 恢复。本技能在用户重启之前，让每个在线成员把当前状态写下来，并逐个核对文件，**全部确认之后**才告诉用户可以重启。

本技能不重启任何东西、不 bench 任何人、不改登记表。

## 身份前置检查

你应该是 team lead（工位以 `_team` 结尾、含 `roundtable/` 和 `TEAMMATE_INFO.json`）。不是 → 停止，告诉用户本技能只在 lead 会话里用。扁平工位（没有成员）→ 直接告诉用户"没有成员，可以重启"，结束。

## Step 1: 列名单

1. 读 `<项目根>/_agent_team_work_zone/<SELF>_team/TEAMMATE_INFO.json`，取 `status` 为 active 或 idle 的成员（登记表说明里 idle 按 active 处理）；benched 的跳过（它们下线时已做过最终 checkpoint）。名单为空 → 先做第 4 项；也没有临时成员，就告诉用户"没有在线成员，可以重启"，结束。
2. 记下当前时间 `T0`：`date -u +%s` 和 `date -u +%Y-%m-%dT%H:%M:%SZ` 各一份。
3. 每个成员的工位绝对路径是 `<项目根>/_agent_team_work_zone/<SELF>_team/teammates/<名字>`（`<项目根>` = 包含 `_agent_team_work_zone/` 的那个目录的绝对路径）。
4. 另用 ListAgents 看 Teammates 下有没有不在登记表里、仍在运行的名字；有就逐个列给用户，说明它们是临时成员，重启后不会恢复，没写到磁盘的内容会丢，由用户决定先对它们 TaskStop 还是不管。（登记成员：有工位、在登记表里；临时成员：传了 `name` 的 Agent 调用，没有工位、不在登记表里；子代理：不传 `name` 的调用。前两种在 Claude Code 里都叫 teammate。）ListAgents、TaskStop 是延后加载的工具时，先用 ToolSearch 加载（`select:ListAgents,TaskStop`）。

## Step 2: 发请求

给名单上每人发同一条消息：

```
The session is about to restart. Run /checkpoint now (trigger: lead_request), then
send your confirmation line "Checkpoint written by …" to team-lead with SendMessage
(plain output does not reach me). Do not start new work.
```

- `/remote-collab` 的查看成员（名字以 `-remotewatch` 结尾）发它自己的最小 checkpoint 请求，不让它删定时任务（会话结束时定时任务会一起消失）：

  ```
  The session is about to restart. Do your minimal checkpoint now (Part A only:
  atwz_checkpoint_write.sh begin … --no-journal, then finish), then send your
  confirmation line to team-lead with SendMessage (plain output does not reach me).
  Keep your scheduled task; do not delete it.
  ```
- SendMessage 报错说没有这个名字的 agent 能收消息（目前见过的原文有 `No agent named 'X' is currently addressable` 和 `No agent named 'X' is reachable.`；以后措辞变了，只要意思是"找不到 / 联系不上叫这个名字的 agent"，都按这一条处理）的，记为"已不在线"，不再等它。
- 同进程成员被 TaskStop 或关闭之后，给它的名字发消息不会报不可寻址，而是把它带着原有对话重新启动（Claude Code 2.1.316 实测）。被 `/bench-teammate` 停掉的成员已是 benched，不在名单里；万一某个 active 成员其实被停掉过，这条消息会把它重新启动，它照样能写 checkpoint，可以接受。SendMessage 的返回里出现 "resumed it as an in-process teammate" 时记下，汇报里注明"它是被重新启动后写的"。

## Step 3: 建一次性提醒，然后结束回合

1. Cron 三个工具（CronCreate、CronList、CronDelete）是 deferred 工具：先用 ToolSearch 加载（`select:CronCreate,CronDelete`），再调用。
2. 算出 10 分钟后的本地时间（cron 用本地时间）：

       date -d '+10 minutes' '+%M %H %d %m' 2>/dev/null || date -v+10M '+%M %H %d %m'

   输出的四个数依次是分、时、日、月；去掉前导零后拼成 `"<分> <时> <日> <月> *"`。
3. `CronCreate`：`cron` 用上面这个表达式，`recurring: false`，`prompt` 原文：

   ```
   重启前检查的等待时间到了：按 prepare-restart 技能第 5 步处理还没回执的成员。
   ```

   （不以 `/` 开头：在 lead 会话里，以 `/` 开头的提示到点时会被当成命令执行（Claude Code 2.1.316 实测）。一次性提醒在空闲的 lead 会话里准时触发；lead 正忙时，到点的提醒排队到回合结束再送进来，不会丢（同一次实测）。）记下返回的任务 ID。
4. 结束回合，等回执。**不在回合里等待**（不跑 `sleep` 循环，也不连续检查）：回合不结束，成员的回执进不来。

## Step 4: 每收到一条回执

对发回执的成员运行：

    bash "<项目根>/_agent_team_work_zone/resources/scripts/atwz_checkpoint_write.sh" verify "<它工位的绝对路径>"

- 输出 `ok last=<时间>`，且这个时间不早于 `T0` → 记为"已确认"。
- `ok` 但时间早于 `T0` → 记为"回执到了但文件没更新"；`incomplete: …` → 记为"文件不全"。回它一句，请它按 `/checkpoint` 重做一次（照 `/checkpoint` 运行 begin 和 finish），再等它的回执。
- 不逐条转告用户；全部确认后一次性汇报。

## Step 5: 结束

**全部确认** → `CronDelete` 那个提醒，然后告诉用户（这是本技能里唯一能说"可以重启"的地方）：

```
N 名成员都已 checkpoint 并核对过文件，可以重启了。重启后运行 /reactivate-team 恢复团队。
```

本团队有 `remote_collab.json` 且 `watch_mode` 为 `"script"`（后台脚本方式）时，加一句："后台查看会随会话结束，/reactivate-team 会重新启动它。"

**提醒到时仍有人没确认** → 告诉用户哪几个、各是哪种情况：

- "已不在线"（报错说找不到）：重启后它会按磁盘上的那一版恢复（写出 `verify` 给的 `last=` 时间，或 `incomplete` / `missing`）；
- 可寻址但没回执：可能在一个长回合里、在等权限提示、或已经卡死，三者从这里分不出来；
- 回执到了但文件没更新或不全：写明缺什么。

然后请用户选：**再等一会儿**（再建一个 10 分钟的一次性提醒，回到 Step 3 第 4 条），或**现在就重启**（这几个成员按磁盘上的旧版本恢复）。用户明确选了"现在重启"之后，才说可以重启。

在此之前，不对用户说"可以重启"或"不用等"。

## 不要做的事

- 不替成员写或改它的工位文件（守则第 1 条）；只用 `verify` 读，不改。
- 不在回合里等回执。
- 不在全部确认（或用户明确选了"现在重启"）之前说可以重启。
