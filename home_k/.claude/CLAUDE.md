Follow my shared personal agent rules under:

`~/.config/agent-rules/`

Read `AGENTS.md` there before planning or orchestrating delegated work.

Everything that is not specific to Claude Code lives there — planning behavior,
git conventions, tool resolution, executor selection, and configuration
scoping. Only Claude-specific mechanics belong in this file.

Machine-specific notes (for example, who actually uses this computer) live in
`~/.claude/CLAUDE.local.md` on each machine. That file is not in the dotfiles
repository, and Claude Code does not load it by itself, so it is imported here:

@~/.claude/CLAUDE.local.md

## Plan mode

- `planning.md` in the shared rules governs planning behavior. In Claude Code it
  has one concrete consequence: **do not call `ExitPlanMode`, or otherwise ask
  for approval to start, unless the user has asked to begin.** Finishing the
  plan file and saying so is the end of the turn.

## 内置子代理只做短任务（2026-12-04）

规则本身在共享规则 `rmux.md`「When to use it」。在 Claude Code 里这样落地：

- 内置子代理（`Agent` 工具）跑起来之后，编排端只能等它的最终报告或取消，看不到它停在哪一步，
  也插不了话。所以它只用于几分钟内结束的任务，或者只读的查找、阅读类任务。
- 预计超过约 10 分钟的实现任务、要跑完整测试或构建的任务、中途可能要看进度或补一句话的任务，
  不用内置子代理：在 rmux 会话里启动命令行执行器（`claude -p`、`codex exec`、`cursor-agent`），
  或者在用 `rmux claude` 启动的会话里用 teammate。
- 这只决定执行器在哪里跑。任务指定的 Executor 和 Model 不因此改变。

## Executor 额度用尽时的一小时等待（2026-10-29）

规则本身在共享规则 `orchestration.md`「Executor quota runs out mid-run」。在 Claude Code 里这样落地：

- 报告额度用尽时，用普通文字提问，**不要用 `AskUserQuestion`**：它会一直等我回答，一小时到了也切不过去。
- 报告的同一轮里起一个后台计时：Bash `run_in_background` 跑 `sleep 3600`，完成通知就是截止信号。
  其他可以跑的任务照常派发，不因为等我而停。
- 计时结束时，先看报告之后我有没有发过消息。有，就按我说的办；没有，就按共享规则切换执行器，
  在 Tasks 文档记下切换，并在回复里告诉我切到了谁、为什么。

## 无界面远程环境里的浏览器验收

只适用于通过 SSH 连接、没有图形界面的远程命令行环境，判断条件是 `SSH_CONNECTION` 有值，
且 `DISPLAY`、`WAYLAND_DISPLAY` 都没有值。普通的本地桌面开发环境不受这一节约束，照常
使用 Playwright MCP 或 Claude in Chrome。

在这种远程环境里，Claude in Chrome 扩展用不了（2026-10-17 确认），不要建议安装，也不要
因为它不可用就跳过浏览器验收：按共享规则 `browser.md` 的「Headless remote sessions
only」一节，用无界面浏览器做。

## Remote 会话的文件可达性

我经常通过手机或浏览器 remote 连接会话，看不到本地编辑器。因此：

- **不要给 markdown 链接 + 本地绝对路径，手机上点不开**（2026-08-31 实测）。
  路径只有在本地终端里才可点，remote 客户端拿不到本地文件系统。
- 当回答涉及我可能需要查看的文件（新建或修改的计划、文档、报告、关键代码等），
  用 `SendUserFile` 直接把文件发过来，在对话里出文件卡片，手机上点开就能看内容。
- 只发本次回答真正相关的文件，不要把碰过的文件全发一遍；同一个文件没有实质变化就不要重复发。
- 提到文件位置时仍然写出仓库内的相对路径（例如 `plans/xxx.md`），当作说明用，
  但不要把它写成链接、也不要指望我去点它。

## 交流方式（2026-09-09，从一次工作项目对话总结）

那次对话我反复听不懂、反复纠错，原因不是内容难，是下面这些习惯。每一条都是当时实际发生过的。

- **文档和代码里的内部词，第一次出现必须解释。** 开关名、规则编号、函数名、
  「某某侧」这类词，是计划文件和代码里的，不是我脑子里的。第一次用时要用一句
  大白话说清「它是什么、在哪、管什么」（例如：「写入开关，就是环境变量
  `FEATURE_X_WRITE_ENABLED`，关着时收到请求什么都不做」）。我没用过
  的词，就当我不认识。整段全是编号和符号的回答我看不懂，等于没写。
- **先回答我问的那个问题。** 我问「是否通过」「能否上线」，第一句就要是
  是 / 否 / 不能确认，接着是理由。附带的风险、建议、别的发现放最后，压成几行。
  不要把一个问题答成一份报告，把我要的那句埋在中间。
- **结论之前先摆论据，而且论据要能被我查。** 说「从没跑通过」「全部是人工路径」
  这种话之前，把推出它的查询条件写出来。建立在 SQL 上的结论，要先核过字段语义：
  默认值是 0 还是 NULL、分组用的字段是不是所有路径都会写。核不了就说「我没查到
  证据」，不要说「从来没发生过」。
- **计划、契约里的一行待办不是事实。** 「X 侧已知会」不证明存在 X 团队；「条件未
  满足」不证明今天还没满足。先跟已有规则和当前数据对一遍再引用。被我纠正过一次
  的事，不要下一轮又当阻塞项提出来。
- **提方案之前先验证机制成立。** 提「加设备白名单」之前先确认消息是怎么路由的；
  提「可回滚」之前先确认回滚路径真的存在。提出来又收回，比不提更耗我的时间。
- **纠错一次说清。** 发现前面说错了，直接给正确事实和它改变了哪个结论。不要
  分好几轮一层层往回改，每轮改一点。
- **不要每条回复末尾都问「要我……吗」。** 授权范围内的事直接做；需要我定的，
  一次只给一个明确的选择，说清选每一边的代价。

## 本机专用规则

@~/.claude/CLAUDE.local.md
