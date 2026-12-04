# Changelog — agent-team-work-zone（中文 Team 版）

所有重要变更都记录在此文件。格式遵循 [Keep a Changelog](https://keepachangelog.com/)，版本号遵循语义化版本 `vMAJOR.MINOR.PATCH`。

---

## v1.4.0 (2026-12-04)

MINOR（向后兼容）：**安装程序不再装进 home 目录（要装请加 `--allow-home`）；重启前检查改由 lead 自己发起；分清三种 agent；过大的 working-context.md 自动归档旧日志；升级改为先复制再替换**。

### 新增
- **安装和升级拒绝 home 目录。** 项目目录就是你的 home 目录时，`install.sh`、`upgrade.sh`、`bootstrap.sh` 和 `npx agent-team-work-zone init` / `upgrade` / `config` 会用醒目的红字说明原因（项目级的 `.claude/` 就是用户级的 `~/.claude/`，框架的设置、hooks 和技能会对这台机器上的每一个 Claude Code session 生效，与框架同名的个人技能和 agent 会被覆盖、没有备份），然后停止，什么都不改；有没有终端都一样，不会等你输入。仍要装在那里，加上 `--allow-home` 重新运行，或先设置环境变量 `ATWZ_ALLOW_HOME=1`，这时不再显示警告。`ATWZ_ASSUME_YES` / `--yes` 不能越过这一步。升级时，检查在任何迁移之前进行，所以从旧版本升级也同样会先停下。
- **working-context.md 太大时自动移走旧日志。** 超过 80 KB 时，checkpoint 把最旧的日志条目原样移到同目录的 working-context.archive.md，文件一般回到 40 KB 左右；最近的 3 条日志和最新的快照总会留下，所以文件也可能仍然更大。什么都不删：移走的条目都在归档文件里；开启了 git 保存的项目里，归档文件也会一起保存。已经很大的文件，会在升级后第一次由脚本写 checkpoint 时一次移走很多条；还在手写 checkpoint 的工位不受影响。重新派生的成员不用读归档文件。
- **分清三种 agent：登记成员、临时成员、子代理。** Claude Code 里，调用 Agent 时传了 name 就会建出一个 teammate（有窗格、做完不结束）。文档现在把有工位、在登记表里的"登记成员"和不在登记表里的"临时成员"分开写：临时成员命名为 <slug>-tmp-<任务>、结果到手就停掉，重启后不会恢复；/prepare-restart 在重启前会把还在运行的临时成员列给你。成员派代理帮忙时不传 name。

### 变更
- **/prepare-restart 改由 lead 自己调用。** 你说要重启、升级或关机时，或会话里出现新版本提示、升级完成信息时，lead 自己先让成员存好进度，全部确认后才告诉你可以重启；你不用再输入这个技能名。新版本提示、升级完成后的"下一步"和迁移的输出也改为这样说：重启之前先告诉 lead 你要重启，等它说可以了再重启。
- **"人数上限"改称"建议人数"。** 按订阅给出的成员人数一直只是建议（超过时请你确认，不会拒绝），各技能和文档里的名称现在也这样写，用户手册里订阅档位那一段也改称"建议人数（只是建议）"，与同页表格一致。重启时唤醒一名成员的开销改写为"至少约 7–8 万 token"。
- 用户手册和 README：不再说"把 home 目录当作项目也可以"，改为强烈建议不要把 agent-team-work-zone 装在 home 目录里（Linux、macOS、Windows 都一样），并写明原因：项目级的 `.claude/` 就是用户级的 `~/.claude/`，框架的设置、hooks、技能会对这台机器上的每个 Claude Code session 生效，与框架同名的个人技能和 agent 会被替换且没有备份；`CLAUDE.md` 会被 home 下的每个项目读到；纳入 git 就要以 home 为根建仓库。没有具体项目时，新建一个目录（例如 `~/my-team`）装在那里。用户手册还说明了安装程序会拒绝装在 home 目录，以及 --allow-home / ATWZ_ALLOW_HOME=1 的用法。
- **升级改为先复制再替换。** 升级时先把新的 `resources/`、`docs/` 复制到旧的旁边，再改名换上去；中途失败时旧的仍在原处，出错信息会说明旧副本在哪里。上一次留下的临时副本会在下次升级时清掉。`_agent_team_work_zone/.gitignore` 加了这些临时副本的四条规则。
- **共用脚本更稳。** 三个 hook 向上找项目根的循环在任何路径写法下都会停下（以前没有 `CLAUDE_PROJECT_DIR`、而 cwd 是相对路径时，hook 会一直跑到超时）；`/remote-collab` 能读出 CRLF 行尾的会议室文档的头部。新增 `resources/scripts/atwz_platform.sh`，工作区里新增 `.gitattributes`（.sh/.md/.json/.conf 在 git 里固定为 LF 行尾）。除此之外，Linux 和 macOS 上的行为不变。

### 修复
- **成员已不在时 SendMessage 的报错有两种写法，现在都认。** 除了 "is currently addressable"，Claude Code 还会报 "is reachable."；凡是意思为"找不到这个名字的 agent"的报错，各技能都按"成员已不在"处理。
- **子代理不再把 checkpoint 写进父成员的工位。** /checkpoint 只在你手里有 /spawn-team、/add-teammate、/reactivate-team 或 /quickstart 发来的派生提示时才运行；成员派子代理时会在任务说明里写明"不要运行 /checkpoint"。
- **/promote-to-team 改名失败时会停下。** 把工位目录改名为团队目录失败时（例如目录里有文件正被打开，或有进程的当前目录在里面），它照实告诉你报错原文，不再接着做后面的步骤；关掉占用这个目录的程序后再运行一次即可。
- **revived_count 的含义统一。** 只有工位里已有真的 checkpoint 时，重新派生才把它加 1；/add-teammate 和 /quickstart 也按这一条记。/add-teammate 遇到已有的工位时，不再覆盖里面的文件。

### Migration（v1.3.1 → v1.4.0）
- 升级会复制新的 `install.sh` 和 `upgrade.sh`（工作区根目录下的这两个），home 目录检查和 `--allow-home` 才能用到已有的安装上。如果你的安装就在 home 目录里，这次升级会在改动任何东西之前停下：用新的 `upgrade.sh` 或 npm 升级时加上 `--allow-home`；用旧的 `upgrade.sh` 时它不会把参数传下去，请改为 `ATWZ_ALLOW_HOME=1 bash _agent_team_work_zone/upgrade.sh`。
- 安装里没有 `_agent_team_work_zone/.gitattributes` 时会新建；你自己的 `.gitattributes` 不会被覆盖，升级只列出框架的规则，由你决定加不加。
- `_agent_team_work_zone/.gitignore` 追加四条规则：`/.resources.old.*/`、`/.resources.new.*/`、`/.docs.old.*/`、`/.docs.new.*/`（已有的不重复加；没有 .gitignore 时不新建）。
- 守则改了（精简守则加了第 12 条、第 2 条改了措辞；lead 守则改为由 lead 自己做重启前检查），所以每个工位 README 里的守则块会整体替换，旧块备份在各 README 旁边。
- 已经超过 80 KB 的 working-context.md，会在升级后第一次由脚本写 checkpoint 时一次移走很多条旧日志到 working-context.archive.md；还在手写 checkpoint 的工位不受影响。
- 升级后要重启：重启之前先告诉 lead 你要重启，等它说可以了再重启；重启后对每个正在运行的团队执行 `/reactivate-team`。

---

## v1.3.1 (2026-11-18)

PATCH（向后兼容）：**`/checkpoint` 由脚本定结构和时间；新技能 `/prepare-restart` 在重启前逐个核对成员的 checkpoint；新增工作守则"只在项目根目录里写文件"；`/remote-collab` 的查看成员不再经 `/loop`；团队人数 3~5 人改为建议值，不再是上限**。

### 新增
- **`/checkpoint` 由脚本定结构和时间。** 新脚本 `resources/scripts/atwz_checkpoint_write.sh`，三个子命令：`begin` 在工位里建两份小草稿（Part A 九节的标题、本次日志条目的各项，都预先写好）；成员只填草稿，不必再读整份旧文件；`finish` 核对九节齐全、各项都有内容、没有留下占位符，才组装出新的 `working-context.md`（`_Last updated:` 时间由脚本写），原子替换旧文件，并接着做 git 保存；核对不过时旧文件原样不动、草稿保留，每处问题各打印一行，补完直接再运行 finish。旧的 Part A 作为一条缩进的"自动保留"条目留在 Part B 末尾，带脚本的标记；带标记的只留最近一份，手写的、旧格式的快照一律不动。上一条日志的逐字原文由脚本换成成员写的一句纪要（"3-4"和"3–4"两种写法都认；上一条的时间不是全文件最新时不降级）。Part B 有"新条目请加在本注释正下方"那行注释的文件按"最新在上"处理，新条目插在注释正下方。条目边界只认带日期的条目标题。`verify` 只核对、不写，输出 `ok last=<时间>`、`incomplete: <缺什么>` 或 `missing`。脚本在 bash 3.2 下可用，zh、en 两份相同。
- **新技能 `/prepare-restart`（重启前检查）。** 重启、升级或关掉会话之前，lead 让每个在线成员 checkpoint，用 `verify` 逐个核对文件，全部确认后才告诉你可以重启；10 分钟后还有人没确认，就告诉你是谁、什么情况，由你选再等一会儿还是现在就重启。用户可以直接输入 `/prepare-restart`，lead 在你说"要重启""要升级""要关机"时也会自己调用。
- **`/remote-collab` 的查看成员直接建定时任务。** 不再经 `/loop`：新脚本 `resources/scripts/atwz_cron_expr.sh` 按间隔算出 cron 表达式（避开 :00 和 :30），`atwz_remote_collab.sh` 新子命令 `cron-expr` 从配置取间隔后调用它，查看成员原样抄进 CronCreate。检查提示不以 `/` 开头、不含 `/loop`；重新派生后的第一轮不再记成 2 轮。间隔限定为 1–59 分钟或 1、2、3、4、6、8、12 小时，最长 12 小时，所以 12 轮最多 6 天，定时任务不会到 7 天自动过期。`resources/agents/tracker.md` 的盯守告警模式同样改为直接建定时任务、按记下的 ID 删除。

### 变更
- **空闲检查钩子 `teammate_idle_checkpoint.sh`** 改看 `finish` 写在 `working-context.md` 开头的时间，不再看文件修改时间：文件只是被写过（手写、写了一半、结构不对）不再算 checkpoint。过渡期间仍按修改时间算：`_agent_team_work_zone/resources/scripts/` 里还没有 `atwz_checkpoint_write.sh` 时，或文件还是没有这一行的旧格式时（后一种情况提醒里加一句"下次请用 /checkpoint 的 begin/finish 写"）。`/remote-collab` 的查看成员（名字以 `-remotewatch` 结尾）仍按修改时间算：它的检查脚本每轮往文件里写一行记录，这就是它的 checkpoint。
- **`/reactivate-team`**：派生前由 lead 对每个成员运行 `verify`，清单里的"最后 checkpoint 时间"取文件里 `_Last updated:` 的值，不全或缺失的标出来。派生提示里，文件缺失、没有 `_Last updated:`、九节不齐或没有 Part B 时，成员不编内容，照常发回执并在行末加 ` Checkpoint incomplete: <缺什么>`，由 lead 处理；汇报里单列这一行。
- **新的工作守则：只在项目根目录里写文件。** 新建或修改的文件都放在项目根目录（包含 `_agent_team_work_zone/` 的目录）下，临时文件最多放到 `/tmp` 或 Claude Code 给本会话的临时目录；要写到项目外，或读用户没有指名的项目外文件，先问用户。不想入 git 的产出放在项目里并加进 `.gitignore`。框架技能写明要读的文件、git 写外层仓库的 `.git/`、工具自己的缓存不算越界。写在工作守则第 7 条下面；成员守则摘录加第 11 条（成员先问 lead）；`/spawn-team`、`/add-teammate` 的派生提示和成员 README 模板加一行"边界"，`/quickstart` 的默认范围加一句。
- **`/checkpoint` 的确认行**：是 lead 或别的成员请你 checkpoint 时，用 SendMessage 把确认行发给它（普通输出到不了对方）。`/prepare-restart` 和 `/bench-teammate` 的请求原文也写明用 SendMessage 回。
- **工作守则第 13 条**：重启、升级或关机前，lead 先运行 `/prepare-restart`；没有收齐确认之前，不对用户说可以重启。
- **结束成员会话改用 TaskStop。** `/bench-teammate`、`/onboard`（换成员模型）、`/quickstart`（重派回来的名字带后缀时）和 `/remote-collab`（改团队名的步骤）不再发结构化的关闭请求：Claude Code 文档里没有这种消息，没有给出逐字写法时，有的成员不会发结构化回执，会一直关不掉。TaskStop 报错时才退回结构化关闭请求，消息里附上对方回执的逐字写法。成员被停掉后不要再给它的名字发消息：那会把它带着原有的全部对话重新启动（Claude Code 2.1.316 实测）。所以 `/remote-collab start` 判断查看成员在不在时，先看登记表，`benched` 的直接重新派生，不先发消息。
- **`/remote-collab check` 按本批计数，只有与本团队无关的改动时不打扰。** `commits=<n>` 和改动文件数改为自上次查看以来的数，不再随本地不合并而累加。一批提交里没有给本团队的文档、没有我方文档的状态变化、排除目录（会议室、归档、两个团队目录）以外没有改动、也没有团队名告警时，只输出 `no updates`，查看成员不发消息、后台脚本不唤起 lead；工作记录和 `remote_seen` 里写 `no updates (<n> commits, nothing for us)`，`status` 看得到。
- **`/remote-collab` 的推送批准写明范围**：这个批准只管本团队发起的推送；多个团队共用一个工作目录时，任何一个团队推送都会带上所有团队还没推的提交。要分开，就各用一份克隆或 git worktree（代价：同一台机器上的团队之间也只能通过提交和合并交换会议室文档）。
- **`/remote-collab` 后台脚本方式的摘要目录**改名为 `<团队目录>/remote_collab_digests/`；查看成员方式仍在查看成员工位的 `digests/`。已写在旧目录里的摘要不迁移，留在原处无害。
- **`_agent_team_work_zone/.gitignore`**：摘要目录的规则收窄，只忽略查看成员工位的 `digests/` 和新的 `remote_collab_digests/`，不再忽略你自己建的其他 `digests/` 目录；补上脚本写入被中断时留下的临时文件（`*.tmp.<进程号>`，逐条列出）；新增 `/checkpoint` 的草稿目录 `.checkpoint_draft/` 和替换文件时的临时文件。
- 查看成员和盯守告警模式的最小 checkpoint（只写 Part A）改用 `atwz_checkpoint_write.sh begin … --no-journal`，再 `finish`。
- 团队人数 3~5 人改为建议值，不再写成上限。Claude Code 对成员数没有硬上限（见官方 agent teams 文档）；超过 5 人时，lead 向用户说明一次协调成本和用量会上升，然后照加，不拒绝、也不要求先让别人下线。改动在 /spawn-team、/add-teammate、/onboard，以及 README 的 lead 守则和技能表里。/bench-teammate 也一并改了：不再说成"腾出在线名额"，改为写明临时下线实际省下的两样——重启后无参 /reactivate-team 不唤醒它（每人约 7–8 万 token 的恢复开销），它也不再收到空闲检查提醒。

### Migration（v1.3.0 → v1.3.1）
- 升级不会因为 `working-context.md` 是旧格式而多提醒：没有脚本记的时间时，空闲检查仍按文件修改时间算，提醒里只加一句"下次请用 begin/finish"。
- 新技能 `/prepare-restart`：之后重启会话或升级之前，先对 lead 说"准备重启"或输入 `/prepare-restart`，等它说可以重启再关。
- 新的 `/checkpoint` 不会删除以前手写或旧格式的"自动保留"快照；它只清理自己写的、带标记的快照。
- `.gitignore` 删掉了旧的 `*/digests/`、`*_team/digests/`、`*_team/teammates/*/digests/` 三行：如果你自己有 `digests/` 目录、一直因为旧规则没入 git，现在它会出现在 `git status` 里，由你决定是否提交。
- 工作守则有变化（第 7 条加了一条，成员守则摘录加了第 11 条，第 13 条里临时下线（bench）那一段改了措辞，不再说在线成员数受上限约束），各工位 README 里的守则块会被整体替换，旧块备份在各自 README 旁边。空闲检查钩子有变化，升级会重新安装钩子。升级后重启会话，并对每个运行中的团队执行 `/reactivate-team`。

---

## v1.3.0 (2026-10-28)

MINOR（向后兼容）：**成员模型按你的订阅来定；新技能 `/remote-collab` 让两台机器上的两个团队通过 git 和会议室协作同一个仓库**。

### 新增
- **成员模型按你的订阅来定。** `/quickstart` 和 `/onboard` 用新脚本 `resources/scripts/atwz_detect_tier.sh` 判断你的订阅档位（Pro、Max 5x、Max 20x、Team / Enterprise、API key，或判断不出），把结果写进 `<团队目录>/model_policy.json`：成员默认模型（Pro 用 haiku；Max 5x 用 sonnet；Max 20x 用 opus；Team / Enterprise、API key 和判断不出用 sonnet）和成员人数上限（Pro 2 人，Max 5x 4 人，Team / Enterprise 4 人，其余 5 人）。`/spawn-team`、`/add-teammate` 从这里取默认值；你在对话里点名的模型永远优先，重新派生的成员沿用登记表里的模型。成员默认永远不用 `fable`：Fable 可能按量付费，成员会话会因此停在同意提示上。技能改不了 lead 自己的模型和思考强度，所以当 lead 当前的设置和建议不同时，结束消息里加一句建议（例如 Pro 时"建议输入 /effort medium"）。`/quickstart` 不问人，直接用默认值；`/onboard` 让你在默认、更省额度、自己指定三种里选。文件说明见 `docs/model_policy_schema.md`。成员的思考强度跟着 lead：Agent 工具的 `effort` 参数对成员不起作用（两种显示方式都实测过），所以只能通过 lead 自己的思考强度来改：`/effort` 或 `claude --effort`。
- **`/remote-collab`**：两名开发者的 Claude 团队在不同机器上，通过 git 和会议室协作同一个仓库。五个子命令：`start`、`pull`、`push`、`stop`、`status`。`start` 先检查前提（工作区已被 git 跟踪、有远端和上游分支、两边团队名不同、两边框架 `VERSION` 相同），再用一条消息问你两件事：怎么查看对方的更新，以及推送方式（推送会推整个分支，包括代码；每次推送前列出要推的提交、等你批准，这是默认；或由 lead 在需要时直接推送）。查看方式有两种，都只 fetch、不动你的工作目录：(1) 默认，一名 haiku 查看成员 `<slug>-remotewatch` 每 30 分钟查看一次；(2) 后台脚本轮询，默认每 50 分钟查看一次，没有常驻成员，没有更新时不花用量，有更新时脚本退出、唤起 lead，由一次性 haiku 子代理写摘要；单人工位不升级也能用这一种。对方发来给本团队的文档时，写一份摘要文件（派给谁、急不急只作建议，由 lead 决定），给 lead 的消息不超过 5 行；对方只推了代码时只说一行。查看成员和子代理都不合并、不派活。查看成员的检查规则单独放在 `resources/skills/remote-collab/watcher_rules.md`；每轮只运行一次脚本：`check` 的新参数 `--journal` 往它的 working-context.md 写一行工作记录（替换上一行，文件不变长），`--loop-job` 记下它已查看的轮数，到 `--respawn-after`（默认 12 轮，30 分钟间隔约 6 小时）时、或本轮有文档且已到一半时，输出 `respawn_due`；查看成员这时请 lead 重新派生它，lead 不问你，按配置里查看成员的名字运行 `/bench-teammate` 和 `/remote-collab start`（由 `/remote-collab` 调用时 `/bench-teammate` 也不再问你），这样查看成员的上下文大多在 10 万 token 以下（超过后 Haiku 单价变为 5 倍）。后台脚本方式用新的 `watch`、`watch-stop` 子命令。成员同进程显示、Claude Code 版本够时，`start` 还会问是否在本机的 `.claude/settings.local.json` 里设 `subagentPromptCacheTtl: "1h"`（同进程成员的提示缓存默认只有 5 分钟，每轮都不命中）。会话重启后，`/reactivate-team` 恢复团队时会自动接着定时查看（两种方式都会）。合并和推送只由 lead 做：不能快进时产生一个合并提交；有冲突一律退回并告诉你；不 stash。查看成员方式下，没有更新时 lead 也会每次查看被唤醒一次：查看成员每一轮结束都会给 lead 发空闲通知，这个关不掉；lead 收到时什么都不做，但这一回合仍有开销，这些空闲通知也会留在 lead 的上下文里，长期开着会让 lead 更早触发上下文压缩（实测：一条空闲通知连同 lead 的回话约 300–350 token，默认 30 分钟间隔一周约 11 万 token；估算：lead 用 Opus 时按 API 牌价约每天 1–1.5 美元。默认 30 分钟，因为定时循环底层是 cron，只有整除 60 的分钟数能均匀触发，30 分钟又在 1 小时的提示缓存之内）。后台脚本方式空闲时没有这些开销。尚未在两台真实机器之间实测，也没有在 macOS 的 bash 3.2 下实测（`atwz_detect_tier.sh` 同样如此）。

### 变更
- **`/check-inbox`**：会议室文档的 `from`、`to`、`cc` 也认 `<团队目录>/<成员>` 写法（例如 `alice_team/lead`），和团队 roundtable 里一样。
- **工作守则第 10 条**加一个例外：`/remote-collab` 的 pull 步骤可以用 `git merge --no-edit` 产生合并提交；有冲突一律 `git merge --abort` 并告诉用户。除此之外仍不做非快进合并。
- **`meeting_room/README.md`**：新增一节，写同一仓库、另一台机器上的团队怎么用会议室：名字写 `<团队目录>/<成员>`，两边团队名必须不同，一份文档同一时刻只有一方在改（发布方发出后不再改它，只在 pull 进对方的 RESOLVED 之后才归档）。
- **`resources/agents/tracker.md`**：盯守告警模式写明"每次 `/loop` 唤醒都回到该成员本人"已经验证，并说明 `/remote-collab` 的查看成员是这种模式的一个用法。
- **`/quickstart` 和 `/onboard` 的结束消息**：交代按你的订阅给成员定了什么模型、怎么用一句话改（"把 <成员名> 换成 sonnet"），需要时再加一句对 lead 自己的模型和思考强度的建议。`/quickstart` 去掉"下一件活怎么派"一条，它和前一段重复。

### Migration（v1.2.1 → v1.3.0）
- `npx agent-team-work-zone@latest upgrade`，或 `bash _agent_team_work_zone/upgrade.sh`。没有用户数据迁移。新技能 `/remote-collab` 会和其他技能一起装进 `.claude/skills/`。已有团队没有 `model_policy.json`，成员默认仍用 sonnet；想用按你订阅档位的默认值，可以让 lead 判断档位并写这个文件（`/onboard` 里"选定成员模型"一步）。工作守则第 10 条有变化（加了 `/remote-collab` 的例外），所以各工位 README 里的守则块会被整体替换，旧块备份在各自 README 旁边（`README.md.rules.bak.<时间>` / `README.md.teammate_rules.bak.<时间>`）。升级还会刷新 `meeting_room/README.md`，并在 `_agent_team_work_zone/.gitignore` 末尾补上缺少的新规则：成员模型策略文件的临时文件，以及 `/remote-collab` 的运行时文件（状态、已查看记录、摘要、查看成员的定时任务、后台脚本的 pid 文件、临时文件），这些文件每次查看都会变；你自己写的行不改。升级后重启 Claude Code 会话，并对每个运行中的团队执行 `/reactivate-team`，让它们加载新增和改过的技能，成员用上新的守则。

---

## v1.2.1 (2026-10-24)

PATCH（向后兼容）：**`/quickstart` 的结束消息说明分窗格的成员怎样接入远程控制**。

### 修复
- `/quickstart` 的结束消息现在直接说明成员怎样各自接入远程控制（到它的窗格里输入 `/remote-control <成员名>`），不再写"还没有验证"。

### Migration（v1.2.0 → v1.2.1）
- `npx agent-team-work-zone@latest upgrade`，或 `bash _agent_team_work_zone/upgrade.sh`。没有用户数据迁移，工作守则也没有变化，因此不会产生 `.bak` 文件。升级后重启 Claude Code 会话，让它们加载更新后的 `/quickstart`。

---

## v1.2.0 (2026-10-24)

MINOR（向后兼容）：**新技能 `/quickstart` 一条命令建好第一支团队；`reconfigure` 有了短名 `config`；"平实用语"段落带上一份起始的禁用词名单；读工位文件和处理承诺的规则更清楚；安装脚本修复**。

### 新增
- **`config`**：`npx agent-team-work-zone config [项目目录]`（或 `atwz config`）是 `reconfigure` 的短名，效果相同。`reconfigure` 仍然可用。源码安装的选项 `bootstrap.sh --reconfigure` 不变。`help` 文字、npm 页面的 README、用户手册、升级指南、模板 README 和安装脚本的提示都改写成 `config`。如果看到 `Unknown command: config`，说明你的 `atwz` 或 npx 缓存的版本较旧：先升级它（`npm i -g agent-team-work-zone@latest`），或改用 `npx agent-team-work-zone@latest config`，或照旧用 `reconfigure`。
- **`/quickstart`**：推荐给第一次使用的人的入口。在项目根目录启动 Claude Code，输入 `/quickstart`，后面可以接一句任务描述。它不提问：看一遍项目，定下至少两人的阵容（成员默认用 sonnet 模型），把团队建好。
- **`/quickstart` 的结束消息**：开头是项目简介和推断的意图，然后是成员表和各自负责什么、怎么和团队配合，以及一个建议的第一个小任务（你说跑才跑）。说明远程控制之前，先判断你的登录方式：远程控制只支持 claude.ai 账号登录，其他登录方式会用一句话说明用不了。
- **`/quickstart` 中途中断后，再输一次会接着做**，同一会话里也一样。它不会覆盖已有的团队；遇到已有团队时，指引你用 `/reactivate-team` 或 `/onboard`。
- **`/onboard` 和 `/spawn-team` 新增快速模式**，只由 `/quickstart` 使用：跳过逐项确认，直接用 `/quickstart` 传进来的答案。这个模式下 `/spawn-team` 允许两人团队。
- **可选的"平实用语" `CLAUDE.md` 段落现在带一份起始禁用词名单**：整个说法禁用的自造词组，以及只禁某种用法的普通词，每条写明该怎么写。已经有这一段的项目，升级和运行 `config` 都不会更新名单；新条目请从 `_agent_team_work_zone/resources/claude_md_optional/plain_vocabulary.md` 手动复制。

### 变更
- **成员把自己的工位文件读到结尾**（派生、唤回、加人时都一样）：只读到一部分时，按提示给出的位置接着读；没读完的文件在回执里写 `Unread: <文件>`，lead 让它读完再派活。派生提示现在写明 lead 的地址（`team-lead`），新成员不再把自己的小骨架文件报成没读完。
- **承诺分三种状态：进行中、已兑现、作废。** 作废由成员提出、lead 裁定，条目保留。超过 14 天的进行中条目、没写日期的条目和旧的自由格式条目，会在唤回回执里报出数量；`/evaluate-team` 会列出过期的承诺。
- **成员守则**：空闲通知里可能带着这一回合的总结，但 lead 不据它行事，所以 lead 需要知道的事（包括问题）都要写进 SendMessage 报告。派生或唤回后 checkpoint 提醒暂停 15 分钟，这一点现在写进了文档。
- **`meeting_room/README.md`**：新增"来自其他仓库的团队"的约定。
- **文档（README 和用户手册）**：推荐第一次使用的人用 `/quickstart`，想自己定角色和阵容的人用 `/onboard`；一定要在项目根目录启动 Claude Code，不要在它的上一层或子目录里启动；第一次启动的信任对话框要选 "Yes, I trust this folder"（高亮的默认项 "No, exit" 会直接退出）；在终端里安装时一路按回车，会把自动权限模式写进你的全局设置；npm 命令写作 `config`。
- **安装提示**：首次安装后，安装脚本的 "Next steps" 和 npm `init` 的提示写明：在项目根目录启动 Claude Code，第一次启动时选 "Yes, I trust this folder"，输入 `/quickstart`；想自己定角色的有经验的使用者用 `/onboard`。升级和 `config` 沿用原来的提示。
- idle hook 的一条注释改写，去掉了内部团队名；代码不变。

### 修复
- **`/spawn-team` 现在可以运行 Bash。** 写团队登记表（jq）和记录派生时间（date）都要用到它；以前缺了它，不是自动模式的会话会多弹权限确认。
- 安装脚本里显示方式的说明写的是用 "Shift+Down" 切换成员。同进程显示时，应在输入框下方的成员列表里用上下方向键选中成员、按回车进入；说明已改正。
- 首次安装时，`.claude/settings.json` 的权限是 600，共用这个项目的其他人读不了。现在是正常权限（默认 umask 下为 644）。

### Migration（v1.1.0 → v1.2.0）
- `npx agent-team-work-zone@latest upgrade`，或 `bash _agent_team_work_zone/upgrade.sh`。没有用户数据迁移。新技能 `/quickstart` 会和其他技能一起装进 `.claude/skills/`。工作守则有变化，所以各工位 README 里的守则块会被刷新，旧块备份在各自 README 旁边（`README.md.rules.bak.<时间>` / `README.md.teammate_rules.bak.<时间>`）。升级还会刷新 `meeting_room/README.md` 和顶层的 `upgrade.sh`。升级不改动你的 `CLAUDE.md`，所以新的起始禁用词名单不会加进你已有的那一段。升级后重启 Claude Code 会话，并对每个运行中的团队执行 `/reactivate-team`，让成员用上新的守则和 skill。

---

## v1.1.0 (2026-10-04)

MINOR（向后兼容）：**新增 `reconfigure` 命令，所有提问改成箭头菜单，警告更醒目，推荐的 `CLAUDE.md` 段落默认加入**。

### 新增
- **`reconfigure`**：`npx agent-team-work-zone reconfigure [项目目录]`（或 `atwz reconfigure`；源码安装：`bash _agent_team_work_zone/resources/scripts/bootstrap.sh --reconfigure`）。在已有的安装上重新做一遍设置：重新同步框架的 skill、agent 和 hook，合并 `.claude/settings.json`（如果你在 `SessionStart`、`TeammateIdle`、`SessionEnd` 上有自己的 hook，会先备份），给 `CLAUDE.md` 补上缺失的框架段落，并把安装时的问题全部再问一遍（两个可选段落、git、显示模式、auto 权限；和首次安装一样，auto 权限菜单默认是"启用"，所以在 `reconfigure` 里一路按回车会把它打开）。它不是重装，也不是升级：用的是已经安装的那一版，并且不改动 `_agent_team_work_zone/` 里的任何内容。需要已安装 v1.1.0 或更高版本；更老的安装请先升级。

### 变更
- **安装和升级时的所有提问都改成箭头菜单**（↑/↓ 切换，回车确认，数字键快选）：语言、可选段落、git、以及源码安装脚本关于已有 `.claude/` 的确认。除可选段落外（见下），默认值不变。没有终端时不提问、按默认处理，与以前相同。
- **两个可选的 `CLAUDE.md` 段落**（"给用户的消息（格式）"和"平实用语"）现在为强烈推荐，**首次安装时默认加入**，没有终端时也会加入（安装脚本会打印去掉的方法：删除带 `<!-- ATWZ-OPTIONAL:<id> -->` 标记的那一段）。**升级从不加入、也不询问**，所以升级后你的 agent 给你写消息的方式不会改变；想加入的话，在终端里运行 `reconfigure`。没有终端时运行 `reconfigure` 不会处理这两段。它们只会被追加，`CLAUDE.md` 已有的内容从不修改或删除。
- **升级时不再询问显示模式和 auto 权限。** 这两项只在首次安装和 `reconfigure` 时询问；升级会保留你现有的设置，并告诉你如何修改。（以前在升级时一路按回车，可能会把 auto 权限打开。）
- **警告更醒目**：以 ⚠ 开头的行用加粗的橙红色，标注为推荐的选项用绿色。只在终端里显示颜色，设置了 `NO_COLOR` 时不显示；写入日志或管道时是纯文本。
- **npm 的 `upgrade`**：识别不出安装的是中文版还是英文版时，会弹出语言菜单（没有终端时仍要求加 `--lang`）。

### 修复
- v1.0.0 的文档说有一个名为 `atwz` 的 npm 小包，可以用 `npx atwz …`。npm 不接受这个名字，所以这个包并不存在。`atwz` 命令本身不受影响：用 `npm i -g agent-team-work-zone` 全局安装主包后，就可以用 `atwz <命令>`；偶尔用一次的话，运行 `npx agent-team-work-zone <命令>`。npm 页面的 README、`help` 文字和各指南均已更正。

### Migration（v1.0.0 → v1.1.0）
- `npx agent-team-work-zone@latest upgrade`，或 `bash _agent_team_work_zone/upgrade.sh`。没有用户数据迁移，工作守则也没有变化，因此不会产生 `.bak` 文件。升级不会加入可选的 `CLAUDE.md` 段落，也不会改动你的显示模式和权限设置；想修改安装时的任何选择，升级后运行 `reconfigure`。

---

## v1.0.0 (2026-10-04)

MAJOR（无破坏性变更）：**用 npm 安装和升级**。agent 团队的工作方式没有变化；本版新增一种安装和升级框架的方式、有新版本时的提示，以及首次安装时的 git 检查。大版本号标记的是新的发行方式。`bash _agent_team_work_zone/upgrade.sh` 照常可用。

### 新增
- **npm 包** `agent-team-work-zone`（需要 Node.js 18 或更高版本，以及 bash 和 jq；不支持原生 Windows）：
  - `npx agent-team-work-zone init [项目目录] [--lang zh|en]`：在项目里（不写目录就是当前目录）铺好 `_agent_team_work_zone/` 并运行安装脚本。项目里已有 `.claude/` 时合并安装：框架的 skill 和 agent 按名字新增或更新，你自己的保留，`.claude/settings.json` 合并（框架的 `SessionStart`、`TeammateIdle`、`SessionEnd` 三个 hook 会替换你在这三个事件上原有的 hook；如果你原来有，安装脚本会先把原文件另存为 `.claude/settings.json.bak.<时间戳>` 并打印路径）。工作区已存在时拒绝执行。不加 `--lang` 时，在终端里会询问语言，没有终端则用英文。
  - `npx agent-team-work-zone upgrade [项目目录] [--yes]`：用包里自带的版本升级已有安装，不需要下载；会自动识别已安装的语言。
  - `--version` 和 `help`。
  - 用 `npm i -g agent-team-work-zone` 全局安装一次，就能使用短命令 `atwz`（`atwz init`、`atwz upgrade`）。另有一个名为 `atwz` 的小包，让 `npx atwz …` 也能用；两者只全局安装其中一个。*（v1.1.0 更正：npm 不接受这个包名，该包并不存在。）*
- **新版本提示**：Claude Code 启动时，一个 hook 会比较你的版本和已发布的最新版本；落后时打印升级命令（npm 方式和源码方式），并提醒升级后重启会话。它每天最多查询一次最新版本号，在后台进行（发现新版本后，每次会话启动都会提示，直到你升级），任何失败都不输出，因此不会拖慢或卡住会话启动。用 `ATWZ_UPDATE_CHECK=0` 或新建 `_agent_team_work_zone/.no_update_check` 关闭。
- **首次安装时的 git 检查**：项目不在 git 仓库里，或工作区不在仓库根目录时，安装脚本会给出警告。在仓库根目录时，会询问是否把 `_agent_team_work_zone/` 纳入 git（强烈推荐，默认是）；回答否则把 `/_agent_team_work_zone/` 加进项目的 `.gitignore`。没有终端时不询问，保持纳入。升级时从不询问。
- `UPGRADE_SOURCE_DIR=<目录> bash _agent_team_work_zone/upgrade.sh`：从本地的一份框架升级，不用下载。

### 变更
- **大版本升级**现在会先说明新的大版本改了什么、升级会覆盖哪些内容（框架文件；各 README 里由框架维护的守则段会被刷新，有备份；`.claude/settings.json` 会重新合并）、哪些不受影响（你在工位和 `meeting_room/` 里写的内容、注册表、`settings.conf` 等数据），并建议先把 `_agent_team_work_zone/` 提交到 git；升级本身不做备份。在终端里确认，或在没有终端时用 `--yes`（`ATWZ_ASSUME_YES=1`）确认。两者都没有时以退出码 3 取消，并说明如何确认（原来只打印 "Upgrade cancelled" 并以 0 退出）。
- 升级结束时提示：重启 Claude Code 会话，并对正在运行的团队执行 `/reactivate-team`——已在运行的会话和成员可能仍在用旧版 skill。
- 源码方式安装（`install.sh`）时，若项目已有 `.claude/` 目录：提问改为说明实际会发生什么（即上面 `init` 所述的合并）；拒绝或没有终端时以退出码 3 退出，并打印完成安装的命令（`bash _agent_team_work_zone/resources/scripts/bootstrap.sh`）。原来以 0 退出。结尾提示现在给出两条升级命令（npm 方式和源码方式）。
- 升级现在也会把顶层的 `_agent_team_work_zone/upgrade.sh` 换成新版（在旧版正在运行时也能安全替换）。
- 可选的 `CLAUDE.md` 段落"给用户的消息（格式）"现在要求标题用一级 Markdown 标题（`# To Be Read By User`），下面跟一行加粗的状态行，更醒目。可选段落只会被追加、不会被改写，所以如果你之前已经加过这一段，你的 `CLAUDE.md` 里仍是旧写法：请参照 `resources/claude_md_optional/user_message_format.md` 手动更新。
- `docs/upgrade_guide.md`：新增 npm、从本地目录升级、大版本升级、新版本提示、升级之后该做什么几节。

### 修复
- 运行安装脚本不再改变已有的 `.claude/settings.json` 的文件权限（原来会变成 `600`）。hook 命令里的项目路径加了引号，路径含空格时也能运行。在确认这一步取消的升级、以及发现已是最新版的升级，不再在 `_agent_team_work_zone/.upgrade/` 里留下一份新框架。

### 已知问题
- 如果你的 `CLAUDE.md` 里框架段落的标题是另一种语言（或被改过名），再次运行安装脚本或升级时，会再追加一份这些段落（再次运行安装脚本时还会把首次安装的问题再问一遍；升级时不会询问）。已有内容不会被修改或删除，重复的部分请手动删掉。计划修复。
- 你自己的 skill 或 agent 若与框架的同名，会被框架的替换，且没有备份。安装前请先改名（或自行备份）。
- 你重新加回 `SessionStart`、`TeammateIdle`、`SessionEnd` 上的 hook，在下一次安装或升级时会再次被替换（每次都会另存一份 `settings.json.bak.<时间戳>`）。其他事件上的 hook 会保留。
- 安装和升级都需要 `jq`（用来写入和合并 `.claude/settings.json`）；没有 `jq` 时会以退出码 1 停下。安装脚本自己检查 `jq` 时仍说它是可选的，这个说法是错的。
- 同时全局安装 `agent-team-work-zone` 和 `atwz` 会失败，因为两者都提供 `atwz` 命令；只装其中一个。*（已不适用：见 v1.1.0。）*
- 新脚本对 macOS 的兼容只做了代码阅读，还没有在 Mac 上实际运行过。

### Migration（v0.5.0 → v1.0.0）
- **用 npm**：`npx agent-team-work-zone@latest upgrade`（没有终端时加 `--yes`）。**用源码**：`bash _agent_team_work_zone/upgrade.sh`。
- 这是大版本，升级会要求确认，并列出会覆盖的内容。没有用户数据迁移；工作守则本版没有变化，所以不会产生 `.rules.bak`。
- 升级后请重启 Claude Code 会话，并对正在运行的团队执行 `/reactivate-team`。

---

## v0.5.0 (2026-10-04)

MINOR（向后兼容）：**能区分"根本没启动"的 teammate 并让它保持可达、共享工作目录的守则、可选的 checkpoint git 保存与 git 锁、广播规则变更的 skill、可选的 CLAUDE.md 段落，以及不碰你自己文件的升级**。

要求：可选的 git 锁需要 git 2.5 或更高版本；其他功能不需要。

### 变更
- TeammateIdle checkpoint hook：计时起点改为 `working-context.md` mtime 与 `.started` 中较晚的一个，刚唤回的 teammate 第一次空闲时不再被要求 checkpoint；提醒文字仍报告距上次保存的时间；没有 `.started` 时行为不变。
- spawn / reactivate prompt 里的守则自愈：替换 teammate README 中旧的完整守则段之前，先把它原样备份到 `README.md.teammate_rules.bak.<UTC 时间戳>`，并在回执里报告；lead 转告用户。
- spawn / add / reactivate prompt 改用绝对路径 `<project_root>`：teammate 的工作目录不一定是项目根，其 Bash 里也没有 `CLAUDE_PROJECT_DIR`。
- `CLAUDE.md.template`（仅新安装）："从报告读 teammate 信号"原则加入：消息可能晚到数小时、`[to X]` 心跳摘要不是报告、约定截止已过且 ping 无回音时可以查已落地的状态（`git log`、已完成的产物）、不对用户说未经核实的沉默原因。
- `/checkpoint` 新增最后一步：项目开启时执行 git 保存，确认行里带上结果；确认步骤变为 Step 6。
- `/spawn-team`、`/add-teammate`、`/reactivate-team` 的 prompt 让 teammate 读本团队的 `RULES_LEDGER.md`、记下尚未记录的规则并在回执里确认；lead 据回执填写账本。
- README skills 表：`loop` 一行改为"监控时定时唤醒（见第 13 条）"，新增 `/broadcast-rule` 一行，"仅限 team lead"的说明也包含它。
- 模板 `.gitignore` 还忽略 teammate 启动标记、hook 日志、idle hook 的计数器、注册表备份，以及写入中断时可能留下的临时文件；守则备份仍纳入管理，因为其中可能有用户内容。
- `bootstrap.sh`：git 低于 2.5 时打印警告（只有可选的 git 锁需要它），没装 git 时提示一行。

### 新增
- 派生和唤回 prompt 新增第 0 步：teammate 在读任何文件之前先写 `teammates/<名字>/.started`（当前 UTC 时间），让 lead 能区分"根本没启动"和"在忙"。
- Ready / Resumed 回执末尾加 `Model: <名称>, ID: <ID>`（照抄 teammate 自己的系统提示，没有则写 `Model: not stated`）；lead 把 ID 记入注册表新增的可选字段 `model_resolved`，与申请的模型或 teammate README 不一致时标出，但两边都不改。`schema_version` 仍为 2；没有该字段的注册表照常可用。
- `/spawn-team`、`/add-teammate`、`/reactivate-team` 新增"无回执"处理：约 10 分钟无回执时，lead 先尽力读 tmux 面板，再拿 `.started` 与派生时间比对，然后把可能原因告诉用户；绝不自动重派。
- tracker agent 新增"盯守告警"模式（模式 B）：低成本的 Haiku teammate 用 `/loop` 等一个结果，检查之间空闲，只在出结果、出异常或停止时给 lead 发消息，必须给出 `stop_when`。
- 工作守则（README 守则块）：
  - 第 1 条：共享工作目录与暂存区纪律——按显式路径提交；禁用 `git add -A` / `commit -a` / `stash` / `pull --rebase` / 非快进合并；用 `pull --ff-only`；不删除已存在的 `.git/index.lock`（一直不消失就告诉 lead）；共享 checkout 里提交、合并、拉取时使用 git 锁；
  - 第 7 条：决策来源（谁提议、谁批准、引原话；成员之间的约定在 lead 裁定前只是提议），以及裁定要写明作废哪些工作；
  - 第 13 条 teammate 部分：保持可达（盯作业就用 `/loop` 排定唤醒再结束回合——队友消息只在回合结束时送达），以及 `.started` 与模型 ID 回执义务；
  - 第 13 条 lead 部分：成员沉默时（消息可能晚到数小时；截止已过且 ping 无回音时只查已落地状态；`[to X]` 心跳摘要不是报告；不自动重派，向用户列出可能原因；用 `/loop` 等待；派生后核对 `.started` 与模型 ID），以及给正在干活的成员发更正时合并成一条完整消息。
- teammate 守则（`teammate_rules.md`，会进每个 teammate 的 README）：加入"本块由框架维护、升级时整体替换、旧块备份为 `README.md.teammate_rules.bak.<时间戳>`"的说明；新增第 8 条（用 `/loop` 保持可达）、第 9 条（决策来源）、第 10 条（共享工作目录与暂存区，以及 git 锁）。
- README 新增「开始之前」一节，用户手册的「快速开始」部分也加入同样的说明：`_agent_team_work_zone/` 要放在项目目录里，并且总在这个目录下启动 Claude Code（常见错误是在 HPC 登录节点的 home 目录里直接启动 `claude`；把 home 目录本身当作项目仍然可以）；强烈推荐把 `_agent_team_work_zone/` 纳入 git（agent 的项目记忆得到备份、可以回滚；可以在另一台机器上拉起同一支团队；多位开发者的团队可以通过 `git push` / `git pull` 协调），并提醒公开仓库注意敏感内容。
- 用户手册新增"已知局限"一节：队友消息只在回合结束时送达；子代理无法运行 `/loop`（Explore 上观察到）；一次内存事故可清空全队（同一受限作业，或同进程模式）；同一系统账号的资源框架看不到，不要按进程名杀进程；跨仓库使用 `meeting_room/` 没有约定；不支持每个 teammate 独立的 git worktree。
- checkpoint 的 git 保存（可选，默认关闭）。每个项目单独开启：`bash _agent_team_work_zone/resources/scripts/atwz_checkpoint_git.sh enable`。之后每次 `/checkpoint` 还会把 teammate 的工位文件存进 git，checkpoint 不会因 `git stash`、一次坏的合并或误覆盖而丢失。
  - `snapshot` 模式（默认）：文件存到私有引用 `refs/atwz/checkpoints/<team>/<name>`；你的分支、`HEAD`、`git status` 和共享暂存区都不受影响，提交历史里看不到它。
  - `commit` 模式：把工位文件提交到当前分支，这个提交只包含这些文件（删除也会提交）；暂存区里的其他内容保持原样；提交钩子照常运行。
  - 设置存在 `_agent_team_work_zone/settings.conf`（`checkpoint_git = off | snapshot | commit`），把它提交进仓库，其他机器就共用同一设置；命令有 `enable` / `disable` / `status`，`enable` 会立刻告诉你在这里是否生效。
  - 每次保存都会重新检查能否保存，并在 checkpoint 确认里给出一行 `saved …` 或 `skipped: …`；checkpoint 不会因为 git 而失败。
  - `list` / `restore` 找回已保存的版本；与之不同的当前文件会先另存为 `<文件>.before-restore.<UTC 时间>`。
  - 快照只留在本机：框架从不 push 它们，普通 `git push` 只推分支，新 clone 也不会取到。
- 共享 checkout 的 git 锁：`cd <项目根目录> && bash _agent_team_work_zone/resources/scripts/atwz_git_lock.sh run -- git …` 让所有 agent 的 git 命令一次只跑一个：别的 git 操作在进行时就等待（从不删除 `.git/index.lock`），最多等 3 分钟，超时以退出码 75 放弃；同一台机器上已存在超过 10 分钟、且持有它的进程已经退出的锁会被清除。commit 模式自动使用这把锁。
- `/broadcast-rule`（team lead 用）：把一条规则变更以一条完整消息发给每个在线 teammate；teammate 把它记进自己 README 的「## Team rule changes」一节并回复 `ACK` 加该规则的编号（例如 `ACK R-20261004-1`）；lead 在 `TEAMMATE_INFO.json` 旁维护一份常设的 `RULES_LEDGER.md`；不在线或尚未派生的 teammate 在派生或唤回时读账本，并在回执里确认。
- 可选的 `CLAUDE.md` 段落，在 `resources/claude_md_optional/`：「给用户的消息（格式）」（由 teammate 汇报触发的消息以**队内简报**开头；需要用户读的内容以 **To Be Read By User** 加一行状态开头：需裁定 / 进展 / 更正 / 静默轮）与「平实用语」（平实的词、不自造名词、少用简写，并附一份写在其中的用户禁用词清单）。首次安装时 `bootstrap.sh` 逐段询问（`[y/N]`，默认不加；没有终端时跳过）；回答 y 才追加，且只追加一次——`CLAUDE.md` 里已有该段的 `<!-- ATWZ-OPTIONAL:<id> -->` 标记就跳过。install/upgrade 从不修改或删除 CLAUDE.md 中已有的内容；它们只追加——缺少框架段落时追加框架段落，可选段落只在你回答 y 时追加。

### 修复
- 注册表写入（`/spawn-team`、`/add-teammate`、`/reactivate-team`、`/bench-teammate`、`/remove-teammate`）：临时文件改为在注册表旁用 `mktemp` 创建（原为共用的 `/tmp/info.json`，两个写入方可能互相覆盖，`/tmp` 与项目不在同一文件系统时最后的移动也不是原子的）；用 `cp -p` 预填，注册表保留原有权限；失败时删除临时文件。
- `/add-teammate`：注册表不存在时按 schema v2 初始化（原文写的是 v1）。
- `/add-teammate` 创建新 teammate 的 README 时就写入 teammate 守则块（带标记），与 `/spawn-team` 一致——之后的升级才能刷新它。
- `/reactivate-team` 第 4 步：jq 示例补上 `info=…` 定义（原来未定义就使用，配合 `mktemp` 会把临时文件建在当前目录）。

### 已知问题
- 两个新脚本对 macOS（bash 3.2 与 BSD 工具）的兼容性只做了代码阅读，还没有在 Mac 上实际运行过。
- git 锁只协调经由它运行的命令，不经过它直接运行的 `git` 命令不会被拦住。另一台机器留下的锁从不自动清除：那台机器崩溃后需要手动删除（在此之前，等待者会以退出码 75 放弃）。同一台机器上的过期锁要过 10 分钟才会被清除。
- checkpoint 快照只在本机（不 push、不随 clone 带走），换一台机器时帮不上忙；把 `_agent_team_work_zone/` 纳入 git 才行。`restore` 无法重建被整个删掉的工位目录。`git push --mirror` 或显式推送 `refs/*` 会把快照推出去。
- `.before-restore.*` 副本会一直留在工位里，直到你自己删除。

### Migration（v0.4.0 → v0.5.0）
- **必做**：`bash _agent_team_work_zone/upgrade.sh`。它覆盖框架文件（`resources/`、`docs/`、`CHANGELOG.md`），刷新顶层 README 的框架 / 守则 / 参考资料三块，刷新每个带守则块的 lead / 扁平工位 README 的守则块，以及每个已有 `TEAMMATE_RULES` 块的 teammate README 的该块（都带备份），追加新的 `.gitignore` 规则，写 VERSION，并重新运行 `bootstrap.sh`（它会装上新的 `/broadcast-rule` skill）。没有该块的 teammate README 不动，下次派生或唤回时补上；块上方的内容从不改动。
- **会留下备份**：本版守则正文和 teammate 守则正文都有改动，所以每个被刷新的 README 旁边都会多一份备份——`README.md.rules.bak.<时间戳>`（顶层 README 与 lead / 扁平工位）或 `README.md.teammate_rules.bak.<时间戳>`（teammate）。它们不会被自动清理。
- **`.gitignore`**：在 `_agent_team_work_zone/.gitignore` 里只追加以下规则，且只追加缺少的，放在一行注释下面：`*_team/teammates/*/.started`、`.hook_logs/`、`*_team/teammates/*/.checkpoint_nudge_count`、`*_team/TEAMMATE_INFO.json.bak`、`*_team/.info.??????`、`**/.README.md.??????`、`/.VERSION.??????`、`/settings.conf.??????`。你自己的行不会被改写、重排或删除。安装里没有 `.gitignore` 时不新建，升级会打印模板版在哪里以及它会忽略哪些文件。
- **不会碰**：升级从不创建、修改或删除 `_agent_team_work_zone/settings.conf`、任何 `<team>_team/RULES_LEDGER.md` 或任何 `TEAMMATE_INFO.json`，也从不修改 `CLAUDE.md` 中已有的内容（只在缺少框架段落时追加）。无用户数据迁移：没有 `model_resolved` 字段的注册表照常可用。
- **可选的 CLAUDE.md 段落在升级时不询问。** 要加的话：`printf '\n' >> CLAUDE.md && cat _agent_team_work_zone/resources/claude_md_optional/<文件>.md >> CLAUDE.md`（文件：`user_message_format.md`、`plain_vocabulary.md`）。
- **git**：可选的 git 锁需要 git 2.5 或更高版本，版本更低时 `bootstrap.sh` 会提示。checkpoint 的 git 保存保持关闭，直到你运行 `atwz_checkpoint_git.sh enable`。

---

## v0.4.0 (2026-10-04)

MINOR（向后兼容）：**checkpoint 安全——teammate 不再写共享注册表、注册表写入改为校验式、子代理不再被卷进 checkpoint 循环；以及升级刷新不再悄悄丢掉你的内容**。

### 变更
- teammate 不再写 `TEAMMATE_INFO.json`：`/checkpoint` 去掉了更新注册表的那一步，注册表只由 lead 写，消除了多个 teammate 同时 checkpoint 时互相覆盖的竞态。
- 注册表 `schema_version` 1 → 2：移除 `last_checkpoint_at` 字段；`/reactivate-team`、`/evaluate-team`、`/sync` 改从 teammate 的 `working-context.md` 文件 mtime 取"上次 checkpoint 时间"。仍带该字段的旧注册表照常可用（字段被忽略）。`/onboard`、`/promote-to-team` 新建注册表时写 `schema_version: 2`，`/spawn-team` 按 schema v2 初始化。
- `/reactivate-team` 的"Last checkpoint"改为显示 `working-context.md` 距今多久（以 mtime 为准），文件的 `_Last updated:` 行作为可读时间；回执为 "Resumed from checkpoint at <时间>. Ready."
- `/checkpoint` 的确认行带上写入者："Checkpoint written by <名字> to <路径>. Trigger: …"。
- SessionStart hook：检测到的 team 不是当前 agent 自己的工位时，提醒改为"对此保持沉默"（重启与上下文压缩两种情况都如此）；原来是"向用户简单提一下"。
- teammate 守则第 2 条（重发）：SendMessage 发送成功即已投递，静默 ≠ 丢失；只有 SendMessage 报错或对方明确说没收到才重发；给 lead 发消息时照抄其注册名。
- 升级时的守则区刷新：存量 README 还没有 RULES 标记时，守则块原先一直延伸到下一个 `## ` 标题，写在守则后面的笔记会被搬进 `.rules.bak`。现在守则块止于最后一行与框架守则相同的行，再延伸到最后一条编号守则（`### N.`）结束，遇到第一个分隔即停：`---`/`***`/`___`、不带编号的 `##`/`###` 标题、或 `<!--`。被并进块的行、留在块外的行都会计数并打 ⚠。标题同名但底下没有任何框架文字的（你自写的守则节）会被跳过。想让笔记留在受管块之外，请用 `---` 或一个不带编号的标题把它和守则隔开。

### 新增
- `/checkpoint` 身份核验（拿不准就不写）：写入前 teammate 先确认工位是自己的（依据自己的 spawn prompt，且工位里有写着自己名字的 `README.md`）；只收到一条点名别人工位的提醒的子代理会拒绝写入并回报。
- `/checkpoint` 在覆写 Part A 之前，先把旧的 Part A 原样存为一条 Part B 记录，误覆写可以恢复。
- `/reactivate-team` 在派生任何人之前先检查 `TEAMMATE_INFO.json` 能否解析（`jq empty`，或 PowerShell 等价命令）；失败则一个都不派生，并给出恢复命令（优先用 `TEAMMATE_INFO.json.bak`，否则从 git 恢复）。
- `/spawn-team`、`/add-teammate`、`/reactivate-team`、`/bench-teammate`、`/remove-teammate` 写注册表改为校验式写入：写临时文件 → `jq empty` 解析检查 → 备份为 `TEAMMATE_INFO.json.bak` → `mv`；任一步失败则不写。因此每次 lead 写注册表都会在旁边留下一份 `TEAMMATE_INFO.json.bak`。
- schema 文档：`scope` 等自由文本字段不得包含 ASCII 双引号（用「」/『』或弯引号），进度描述不要写进注册表。
- teammate README 的守则块（`TEAMMATE_RULES`）在升级替换前先备份：`<README>.teammate_rules.bak.<时间戳>`，并打 ⚠。原先内容有差异就直接替换、不备份。

### 修复
- idle checkpoint hook 不再把子代理逼进 checkpoint 循环：payload 带 `agent_id`（只在子代理调用中出现）时提前退出；提醒文字也告诉子代理或没有写文件工具的 agent 忽略本提醒并回报派生者。
- 从 v0.3.1 及更早版本升级时，写在 Troubleshooting 一节之后的用户内容（例如 `<!-- USER:* -->` 段）不再被覆盖：参考资料块止于最后一行与框架文字相同的行，而不是文件末尾。
- 升级写文件改为出错不中断、保留权限：备份写不进去时该块原样不动（打 ⚠ "NOT refreshed"），迁移继续；临时文件建在目标文件旁边，被改写的 README 保留原权限（原先会变成 600），新建的 `VERSION` 也用正常的默认权限。

### 已知问题
- 五个 skill 的校验式注册表写入仍使用固定的临时路径 `/tmp/info.json`，两个 lead 恰好同时写入时可能互相冲突；而且 `/tmp` 与项目不在同一文件系统时，最后那步 `mv` 不是原子操作。v0.5.0 修复。
- 如果你是从 v0.3.1 或更早版本升级到 v0.3.2 的，那次升级可能已经把你在顶层 README 的 Troubleshooting 之后自行添加的一节（例如 `<!-- USER:* -->` 段）覆盖掉了，且没有备份。v0.4.0 能防止以后再发生，但无法找回。请检查该 README，如有缺失，从 git 恢复（例如 `git log -p -- _agent_team_work_zone/README.md`）。
- `/add-teammate` 仍写着"按 schema v1 初始化"，而 `/spawn-team` 写的是 v2。无害（它只是追加一条记录），v0.5.0 修正。

### Migration（v0.3.2 → v0.4.0）
- **必做**：`bash _agent_team_work_zone/upgrade.sh` 覆盖框架文件，刷新顶层 README 的框架 / 守则 / 参考资料三块，刷新每个已有守则块的 lead/扁平工位 README，刷新每个已有 `TEAMMATE_RULES` 块的 teammate README（带备份），并写 VERSION。还没有该块的 teammate README 不动，等它下次被 spawn/reactivate 时自行补上。
- **每个已带该块的 teammate 工位都会留下一份 `.teammate_rules.bak.<时间戳>`**：本版改了 teammate 守则文字（第 2 条），所以这类块一定有差异，替换前都会先备份。完整守则文字本版没有变，所以 lead/扁平工位只有在你改过守则块、或它还没有标记时才会产生 `.rules.bak`。
- **无用户数据迁移**：已有的 `TEAMMATE_INFO.json` 不会被修改；`schema_version: 1` 且带 `last_checkpoint_at` 的注册表照常可用，该字段被忽略。
- **可能新出现的文件**：`TEAMMATE_INFO.json.bak`（每次 lead 写注册表后留下）、`*.rules.bak.<时间戳>` 与 `*.teammate_rules.bak.<时间戳>`（刷新时内容有差异才会留下）。它们不会被自动清理。
- **此前升级遗留的文件权限**：升级到 v0.3.2 时，被改写的 README 和 `VERSION` 可能变成了 `600` 权限。v0.4.0 会保留文件现有的权限，不会自动恢复；如果看到这些文件是 `600`，可用 `chmod 644 <文件>` 恢复。
- **请留意迁移打印的 ⚠ 行**："taken into" 守则块的文字在备份里；"kept outside" 块外的文字原样未动，可能是旧版框架文字，也可能是你自己的内容。

---

## v0.3.2 (2026-07-21)

PATCH（Bug 修复，完全向后兼容）：**工作守则 + 五节框架参考资料现能随升级实际刷新到存量安装，teammate 精简守则改为自愈替换（消除双套并存）**。

### 修复
- **守则随升级刷新**：此前"工作守则"章节在 README 的 `FRAMEWORK:START/END` 标记之外，任何一次 `upgrade.sh` 升级都刷不到它——存量安装的守则永久停留在初装版本。新增独立的 `<!-- RULES:START/END -->` 标记 + `common.sh` 三个新函数：`replace_marked_section`（通用 marker 区块替换器）、`ensure_rules_markers`（存量自愈：条数不敏感、双语标题都认，缺标记时自动定位守则区并注入）、`refresh_rules_section`（编排：自愈 → 与源比对 → 仅在有实质差异时先备份旧块再替换）。迁移脚本现在会遍历**所有工位 README**（扁平工位 + `<team>_team/` lead 工位），按需刷新守则区。
- **参考资料随升级刷新**：README 里"预置 Skills / 通用 Custom Subagents / 角色原型速查 / 团队创建的角色定义存储 / Troubleshooting"这五节此前也在标记之外——装机后**永不更新**，用户查到的命令/技能表可能早已过时。新增 `<!-- REFERENCE:START/END -->` 标记 + `common.sh` 两个新函数：`ensure_reference_markers`（存量自愈：按"预置 Skills"标题定位，注入标记，止于文件末——五节合计一个区块）、`refresh_reference_section`（编排：自愈 → **直接覆盖**，不比对不备份，因为这五节是纯框架内容，没有可保留的用户定制）。迁移脚本对顶层 README 新增一次调用；工位 README 从不含这五节，不进工位遍历。
- **README 守则区开头句改写**：原"每个 agent 必须将以下守则完整复制到自己工位的 README"与新的非对称分发机制矛盾（teammate 实际带的是精简子集，不是全套）。改为"本守则由框架维护，随升级刷新；扁平工位与 team lead 带全套（就地刷新），teammate 带精简子集（`resources/teammate_rules.md`，由 `/spawn-team` 写入）；请勿手改本区块——改动会在下次升级被覆盖，要定制请改标记块之外的用户区"。

### 新增
- **teammate 精简守则分发 + 自愈替换**：新增 `resources/teammate_rules.md`（7 条摘录，`<!-- TEAMMATE_RULES:START/END -->` 标记包裹，内容独立于 13 条完整守则）。`/spawn-team` 建 teammate 工位骨架时即写入该文件内容；`/spawn-team` 与 `/reactivate-team` 的 spawn prompt 都新增一句自愈指令——若 teammate 的 README 里还留着旧的完整守则区（标题匹配"工作守则"且不在 `TEAMMATE_RULES` 标记内），**用精简块替换掉它**（消除新旧两套并存）；若没有旧守则区、也没有 `TEAMMATE_RULES` 块，则追加。迁移脚本对已有 `TEAMMATE_RULES` 区块的 teammate README 按差异刷新（无备份）；尚无该区块的存量 teammate 工位，迁移不动它，留给下次 spawn/reactivate 时自然补齐。
- **teammate 守则补充两条**：第 1 条补充"同侪间的交流协作（提问/共享/质疑/互助）鼓励且是 team 的核心价值，但正式任务分配与优先级是 lead 的协调职责"；第 7 条补充"你发的、各接收方都已 RESOLVED 的报告，由你自行归档"。

### Migration（v0.3.1 → v0.3.2）
- **必做**：`bash _agent_team_work_zone/upgrade.sh` 自动覆盖框架文件 + 刷新守则区 + 刷新参考资料区 + 写 VERSION。
- **无用户数据迁移**：`TEAMMATE_INFO.json` `schema_version` 仍为 1，无字段改名。完全向后兼容。
- **存量 teammate 工位**：若已有 `TEAMMATE_RULES` 区块且内容有差异，会被自动刷新；若尚无该区块（含仍留着旧完整守则区的情形），迁移不动它——下次该 teammate 被 spawn/reactivate 时，由 teammate 自己按自愈指令替换或追加。

---

## v0.3.1 (2026-06-22)

PATCH（Bug 修复 + 体验改进，完全向后兼容）。

### 修复
- **`bootstrap.sh` §6/§7 设置写入目标修正**：显示模式（`teammateMode`）和权限模式（`permissions.defaultMode:"auto"`）现恒写入**全局 `~/.claude/settings.json`**。此前默认写项目级 `.claude/settings.json`——但 `permissions.defaultMode` 项目级被 Claude Code 明确忽略（只有全局生效），`teammateMode` 亦为用户级设置，项目级无效。

### 改进
- **`bootstrap.sh` §6 重做为"显示模式选择"**：新增可启用分面板（`auto`）的选项（此前仅能切 `in-process` 隐藏面板）；更新过期文案（CC v2.1.179 起默认 `in-process`）；默认高亮"不修改"（第 3 项）。

### 体验
- **`bootstrap.sh` §6/§7 + `upgrade.sh` 主版本确认门**改为上下箭头选择菜单（新增可复用 `choose_option` 函数），取代原 `y/n` 文字输入。

### 文档
- 更正 `reactivate-team/SKILL.md` 和 `spawn-team/SKILL.md` 的 `teammateMode` 取值表：`in-process` 为默认（自 CC v2.1.179）；新增 `tmux` 和 `iterm2`（CC v2.1.186+）；移除非法值 `split-pane`；补充用户级/单会话覆盖说明。

### Migration（v0.3.0 → v0.3.1）
- **必做**：`bash _agent_team_work_zone/upgrade.sh` 自动覆盖框架文件 + 写 VERSION。
- **无用户数据迁移**：`TEAMMATE_INFO.json` `schema_version` 仍为 1，无字段改名。完全向后兼容。
- **建议升级后**：重新运行 `bootstrap.sh`，重选显示模式 / 权限模式（此前在项目级设置的偏好对 CC 无效，需在全局重设）。

---

## v0.3.0 (2026-06-22)

MINOR（新增功能，向后兼容）：**新增 `CLAUDE.md`（always-loaded 操作指令）**。无破坏性变更。

### 新增
- **`CLAUDE.md`**：面向「使用本框架的项目」的常驻操作指令——含操作层精华原则（文件优先、管好自己的文件、判活、checkpoint、lead 协调/teammate 实现、teammate 信号判读）+ **Coding Engineering Principles**（在 MIT License 下逐字引用 [multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills)，基于 Andrej Karpathy 对 LLM 编码陷阱的观察，见仓库根 README 致谢）。
- **bootstrap 装 CLAUDE.md 进项目根**：无 CLAUDE.md 则创建；已有则把上述两节追加（不覆盖你的内容），幂等。

### Migration（v0.2.0 → v0.3.0）
- **必做**：`bash _agent_team_work_zone/upgrade.sh` 自动从 v0.2.0 升到 v0.3.0，并在重跑 bootstrap 时把 CLAUDE.md 装进项目根。
- **无用户数据迁移**：`TEAMMATE_INFO.json` `schema_version` 仍为 1。向后兼容。

### 备注
- zh + en 双语对称。

---

## v0.2.0 (2026-06-20)

适配 **Claude Code 2.1.178** 的 agent-teams API。**要求 Claude Code ≥ 2.1.178。** 本版无新增功能——是必要的 Claude Code 适配。

### 适配 2.1.178 API 变更
- **`/reactivate-team` 删除 Step 0**：`TeamCreate`/`TeamDelete` 工具已被 2.1.178 移除。每个 session 自动创建唯一会话级 team（`session-<id>`）、teammate 退出自动清理、磁盘不再累积 ghost——reactivate 直接 `Agent(...)` 重 spawn 即可。
- **`Agent(...)` spawn 调整**：不再传 `team_name`（已被忽略）；**不设 `mode`**——teammate 权限模式无法在 spawn 时单设，**继承 lead 当时的模式**。要 teammate 起手即 auto，设 `permissions.defaultMode:"auto"` 或先把 lead 切 auto；`bootstrap.sh` 新增交互询问（默认开、强烈推荐）。
- **idle hook 三级工位定址**（`teammate_idle_checkpoint.sh`）：T1 payload team_name（旧版兼容）→ T2 由 name 派生 `${name%%-*}_team`（主路径）→ T3 glob 兜底（命中 >1 → exit 0 不猜）。根治跨 team 同名 teammate 误判。
- **`<slug>-<role>` 命名约定**：新 teammate 名须为 `<slug>-<role>`（slug = 工位名去 `_team`、单 token 无连字符），使 hook 能从 name 反推工位。存量旧名靠 T3 兜底，不强制改名。
- **bootstrap CC 下限**抬到 `2.1.178`，不达标硬退出。

### Migration（v0.1.0 → v0.2.0）
- **必做**：`bash _agent_team_work_zone/upgrade.sh` 自动从 v0.1.0 升到 v0.2.0（覆盖框架文件 + 写 VERSION + 打印破坏性告知）。
- **无用户数据迁移**：`TEAMMATE_INFO.json` `schema_version` 仍为 1、无字段改名。
- **升级前确认 Claude Code ≥ 2.1.178**。CC ≤ 2.1.177 请留在 v0.1.0。

### 备注
- zh + en 双语对称。
- 本版为 **team-only**：会话级 team 由 Claude Code 自动建/清。

---

## v0.1.0 (2026-06-12)

**首次公开发布**——完整的多 agent 协作框架。

### 内容

- 完整的多 agent 协作框架（基于文件、12 条工作守则、扁平 + team 混合架构）
- Skills、subagents、hooks、role archetypes、bootstrap 工具链
- 一键 `upgrade.sh` 升级（从 GitHub main 拉 latest）
- 友好 `install.sh` 首次安装入口
