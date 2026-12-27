# 任务桥、记忆和角色表现的源码核查

2026-12-28（Mac 本地日期） · V0.1 调研。对应 [立项书](../PROJECT.md) 第 5、7、8 节和 A02、A05、A06。

**建议保留两个入口。** 角色收到触摸、工作心跳或审批时，本地即可决定怎么动。只有用户在任务界面确认委托，任务层才有权启动执行后端。后续首测优先用 Codex App Server 的标准输入输出，先用模拟服务验证协议，再在临时目录处理虚构文本。先不接现有 GUI 线程、不从日志推断授权、不把角色挂件做成通用命令入口。

## 证据范围

通过匿名 GitHub API 固定各库的 HEAD 和递归文件树，再从 `raw.githubusercontent.com` 仅取指定提交的文本。核对了 58 个文件与树中对应的 Git blob ID。表中是包清单版本和提交时间（UTC），并不保证仓库 HEAD 已打成同名发行包。下文行号链接固定到实际读过的版本，按需抽查了关键路径，未审计全部依赖。

| 项目 | 包版本与提交 | 遴选文本 | 许可证据 |
| --- | --- | ---: | --- |
| Codex Pet Sidecar | [0.1.0 · 748dbd79](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/package.json#L1-L5) · 2026-05-06 | 18 | [MIT，2026 Codex Pet Sidecar contributors](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/LICENSE#L1-L13)。[NOTICE](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/NOTICE#L1-L9) 按来源区分生成脚本、示例精灵 Olive 和图标。 |
| BigFatFish | [0.3.0 · ffbe5d8f](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/package.json#L1-L6) · 2026-11-06 | 20 | [MIT，2026 MeteorNOX](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/LICENSE#L1-L13)。[第三方声明](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/THIRD_PARTY_NOTICES.md#L1-L6) 明确原图、GIF、音频不在再授权范围，另有 BSD-3-Clause 和 Electron 等依赖。 |
| Coding Wife | [0.1.6 · f19391d6](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/package.json#L1-L6) · 2026-07-21 | 20 | [MIT，2026 Coding Wife contributors](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/LICENSE#L1-L13)。[发行说明清单](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/resources/legal/THIRD-PARTY-NOTICES.md#L17-L44) 单列 Cubism Web 5-r.5 Core、Framework 和 Hiyori（插画 かにビーム，建模 Live2D）。 |

**实际做过**的是取回和核对源码文本、查阅官方文档。未运行三款产品、下载角色资产、读取本机账号或对话、启动 App Server 或接入模型。以下计时、阈值与容量均为代码常量。没有这些产品在目标机上的 CPU、GPU、内存、功耗、网络或 Token 对比实测。代码未移植，如日后复制实质部分，按[具体版本的 MIT 条款](https://opensource.org/license/mit)保留版权及许可声明，并逐项复核依赖及资产。

## 1. Codex Pet Sidecar · 适合借鉴进程和命令边界

**静态源码**

- [Tauri 2 窗口配置](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/tauri.conf.json#L12-L38) 使用 288 × 368 透明、无边框、置顶窗口，启用 `macOSPrivateApi`，CSP 设为 null。[Rust 入口](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/lib.rs#L23-L67) 注册托盘、角色导入与切换、启动、发消息、停止、审批等命令，通过异步通道向 UI 发事件。仅看透明配置无法证明不规则轮廓外的点击能透到底层窗口。
- [动画表](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src/domain/petAnimation.ts#L35-L113) 将等待、出错、回复、运行、待机定成优先级。非待机序列重复 3 次再循环待机，待机帧时长乘 6，减少动态时仅取首帧。[React 动画钩子](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src/hooks/usePetAnimation.ts#L33-L74) 以一次性计时器直接修改背景位置，状态变更清掉旧计时器并从新序列第 0 帧开始。能减轻每帧组件更新，无法直接沿用上一帧的手腕、视线或翻页位置。
- [启动与记忆](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/commands.rs#L99-L138) 依据角色 ID 选择可编辑记忆文件，[拼装指令](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/prompt.rs#L3-L17) 时注入人格和整份记忆。[默认配置](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/state/config.rs#L45-L99) 为临时会话与 Safe 模式，环境主动请求、截屏关闭。[线程参数](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/session.rs#L361-L404) 切换持久化标记，Safe 仍有工作区写入权限，Power 可放开沙箱。[启动路径](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/session.rs#L71-L107) 调用 `thread/start`，所查路径未见按持久化线程 ID 恢复旧任务。
- [用户输入与主动轮次](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/session.rs#L145-L245) 由互斥锁和轮次 ID 跟踪，用户输入会尝试中断主动轮次。[观察循环](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/commands.rs#L246-L339) 每轮休眠 60 秒，启用后由[频率和静音检查](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/proactive/mod.rs#L36-L63)决定是否启动一次额外模型请求。模型最终选择保持安静，仍可能已经产生推理费用。

**容易误读的三处细节**

1. [子进程启动](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/process.rs#L14-L54) 在 PATH 找到二进制时直接构造命令，[参数只出现在登录 shell 回退函数](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/process.rs#L67-L92)。两路都从标准错误等 WebSocket 地址，超时为 10 秒。按源码预期，直启可能无法按预期进入服务模式，实际行为取决于 CLI。另见 [JSON-RPC 实现](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/json_rpc.rs#L78-L124) 的 `jsonrpc` 字段和[握手顺序](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/session.rs#L81-L90)，与现行官方示例有差异。未经版本配对，不能作为即插即用的客户端。
2. [审批载荷](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/approvals.rs#L31-L56) 区分命令、文件和权限，但允许一次权限时构造固定网络请求，未逐项投影用户选择的授权范围。灵栖应只授予后端请求、产品允许且用户明确选择的交集。
3. [事件归一化](https://github.com/treygoff24/codex-pet-sidecar/blob/748dbd796f10e775dc193c5621384bfd089a8166/src-tauri/src/runtime/session.rs#L428-L466) 将普通以及未知轮次的 `turn/completed` 映射为同一完成事件，这个分支没有读取 `turn.status`。灵栖需先对齐线程、轮次和最终状态，避免把“中断已经结束”演成“工作已完成”。

**取舍建议**　借鉴托盘、命令、事件和角色记忆分层。每个角色独立保留已确认的偏好，只给当前项目送入必要摘要。首幕的“戳一戳”只抢占身体表现，绝不调用任务中断。避免继承后台主动推理、任意工作区写权限和整份记忆注入。

## 2. BigFatFish · 适合借鉴草稿和可见性设计

**静态源码**

- [工作台服务](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/service.mjs#L21-L67) 从观察面板取得行记录，将自有执行器的草稿和队列另行汇总。[会话观察器](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/session-monitor.mjs#L254-L290) 将会话目录交给工作线程，按设定启停，[初次加载](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/session-monitor.mjs#L180-L213) 可能需要分块扫描既有 JSONL。只在工作线程做 I/O 仍会产生磁盘和 CPU 成本。灵栖首轮不读取此类日志。
- [草稿与启动](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L291-L345) 校验目录、工具与消息，生成 UUID，设为 draft，确认后排队。同一草稿再次启动会被状态检查挡住。[时限常量](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L9-L18) 使草稿在 10 分钟后过期。[聊天工具](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/task-tools.mjs#L75-L93) 走明确文本确认分支，工作台可从 UI 单独启动。确认草稿与允许后端某一次具体写入应分开记录。
- [命令计划](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L447-L459) 为新建任务准备 `exec --json`，续跑使用 `exec resume <session-id>`。后者没有再次传原沙箱参数。[实际启动与事件](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L618-L671) 指定原目录、从标准输入传文本，解析 `thread.started`、`item.completed`、`turn.completed`、`turn.failed`。[停止](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L356-L380) 处理排队和执行中两种路径，活跃进程还会走[进程组回收](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L719-L727)。
- [长期记忆](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/memory.mjs#L5-L46) 有称呼、偏好、长期要求、项目、决定、近期六类，目标最多 40 项，每项截至 160 个 JS 字符单元。[组装提示](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/memory.mjs#L105-L143) 以 4096 字节为预算，先去掉未固定的旧近况。字节预算不能直接当作 Token 数。[遗忘与清空](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/memory.mjs#L235-L262) 可把内容放入禁止记忆列表，而清空函数只清 `items`。灵栖需区分“不要再记这个主题”和“删除全部内容”，后一项还应清理屏蔽文本、派生摘要和索引。
- 两组不同的工具入口容易混淆。[MCP 服务](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/mcp.mjs#L6-L43) 暴露额度、用量、状态、打开挂件四个工具，`work_task` 在[角色聊天工具集](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/task-tools.mjs#L48-L92)里。[聊天提供方](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/chat/provider.mjs#L3-L65) 采用 Chat Completions 形式的 SSE，拼装分块工具参数、统计用量并检查结束标志。接入某个模型协议不会自动赋予它桌面执行能力。

**文档与实现需分开看**

- [工作台说明](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/docs/WORKBENCH.md#L23-L36) 和[工具提示](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/task-tools.mjs#L28-L36) 将续跑限定在已结束的自有任务。实际 [find](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L258-L262) 按任务键查询，[createDraft](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L305-L329) 核对来源、工具和会话 ID，在这条调用链未见显式校验来源已到终态。灵栖需在创建草稿和最终发送两个时点验证，同时检查线程内是否另有在途轮次。
- [保存和恢复](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L166-L198) 持久化时排除事件数组，任务本身可能带正文，写入出错被捕获，重启后把活跃项改为中断。[子进程关闭](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L695-L708) 在未收到终态时可凭零退出码判成功。灵栖遇到持久化失败应停在提交前，已发未收到回执则进入“待核对”。任务输出和原文默认不入日志。
- [工作目录判断](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L126-L137) 比较路径前缀，[准入函数](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L291-L303) 用 `path.resolve` 和文件状态检查。路径字符串合规本身无法证明后端的实际读写范围。上游还有[自动审核和宽权限选项](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/runtime/workbench/runner.mjs#L57-L64)，本项目不采用。

**对 A04 和 A07 的直接启发**

[Electron 窗口](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/desktop/main.cjs#L197-L223) 在 macOS 使用 panel，禁用后台节流。[指针转发](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/desktop/main.cjs#L68-L84) 隐藏时提前返回，位置变化才通知 UI，但[50 毫秒指针定时器和 1 秒可见性检查](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/desktop/main.cjs#L263-L274)仍会被调度。[命中逻辑](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/desktop/ui/input.js#L19-L70) 在按下后保持交互，释放、取消或失焦后恢复判定，避免移动的手或发丝吞掉松开事件。

[解码线程](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/desktop/ui/alpha-worker.js#L3-L54) 对多帧取逐像素最大 alpha，尺寸上限 1024，超出帧数、面积或耗时预算时退到矩形。[命中缓存](https://github.com/RKKKKK/BigFatFish/blob/ffbe5d8fc0cc91d637c27880fba3d0da09a377c0/desktop/ui/render.js#L72-L97) 目标为 8 个条目、8 MiB，按镜像和 alpha 大于 10 判定。动作经过的透明空位仍可能挡住点击。建议灵栖采用随姿态更新的头、躯干及手部轮廓，拖动期间维持手势归属，释放后立即按当前轮廓重算。要在底层放实际可点击目标验收，不能只看透明截图。

## 3. Coding Wife · 最值得复查的两条链路

**上游声明**　[目标环境](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/README.md#L17-L24) 为 Apple Silicon、macOS 14+ 和用户选择的可写 Git 仓库。[主窗口配置](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/tauri.conf.json#L12-L40) 是可调大小的工作台。上游的演示或发布说明无法验证灵栖的透明桌面交互。

**静态源码 · 从委托到审批**

1. [子进程管理](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/process.rs#L383-L435) 在启动前后复核二进制元信息，以 `stdio://` 启动 App Server，重建子进程环境并分离支持进程。[握手](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/supervisor.rs#L2948-L2979) 在检查响应后发 `initialized`。值得借鉴生命周期管理，环境变量清单仍须独立设计。
2. [主线程新建与恢复](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/protocol.rs#L278-L337) 显式设置模型、目录、审批和工作区写权限。[回执校验](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/protocol.rs#L944-L987) 与[目录复核](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/supervisor.rs#L1386-L1428) 对比后端实际返回的约束与当前目录。发送前还会[同时检查在途与已活动的轮次](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/supervisor.rs#L1544-L1578)。灵栖的只读审计应使用更窄权限，保留对回执的核验。
3. [请求登记](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/requests.rs#L450-L553) 用 RPC ID、方法和参数摘要区分重复与冲突，复用待处理项或已答复结果，拒绝同 ID 不同内容。新请求[匹配线程、轮次和子项](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/requests.rs#L132-L142)，[响应](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/requests.rs#L561-L604) 按载荷区分命令、文件和权限。内存中去重仅适用于同一连接上下文，不能代替重启后的任务提交凭据。

**静态源码 · 从工作事实到 Live2D**

1. [PresenceDirector](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/presence.rs#L362-L422) 接收工作开始、消息、待决、完成和失败，[按来源排优先级](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/presence.rs#L1410-L1432)，[合并同类并限制排队](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/presence.rs#L834-L888)。[配置](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/presence.rs#L31-L43) 中默认冷却 30 秒，长任务观察点为 45 和 120 秒，主消息队列最多 16 项。并非所有事件都要等同一个冷却周期。
2. [辅助轮次](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/protocol.rs#L798-L824) 另行请求模型，[输出约束](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/protocol.rs#L742-L757) 限定简短文本与六个语义提示。[发布前](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/presence.rs#L959-L997) 检查请求仍有效、作用域匹配且没有取消，记录延迟和用量。即使[辅助沙箱](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/codex/protocol.rs#L340-L406)限制工作区写入和工具联网，调用模型仍可能产生费用。灵栖的 A02 用本地状态映射和模板即可，不为每次进度再开一个模型轮次。
3. [模型映射表](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/character/semantic_mapping.rs#L10-L61) 另外包含 thinking，七个槽可指向具体动作、表情或中性态。[验证](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/character/semantic_mapping.rs#L77-L132) 检查版本、清单摘要格式及 ID 是否在该类资源中。导入有[100 MiB 总量、32 MiB 单文件和 8192 边长等限制](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/character/validation.rs#L27-L31)，Unix [逐级打开相对路径并禁止跟随符号链接](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src-tauri/src/character/validation.rs#L478-L509)。这些是导入限制，不能当作显存预算。
4. [渲染控制器](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/character-controller.ts#L429-L459) 忽略相同语义提示。[动作加载](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/cubism-character-model.ts#L419-L480) 为每次请求分配新序号，异步文件迟到时只有最新序号可以生效。[每帧更新](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/cubism-character-model.ts#L509-L535) 依次恢复参数、推进动作与表情、保存基姿，再按条件更新眨眼，叠加呼吸、物理和姿势。动作占用时不额外启动自动眨眼。这是一份可追踪的写入顺序，换模型仍要验证眼、脸、肩、衣摆各自的控制权。
5. [隐藏、减少动态与正常模式](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/character-controller.ts#L575-L648) 分开处理。隐藏会取消帧请求。[像素倍率上限 2、最大时间步 1/15 秒](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/character-controller.ts#L27-L30) 限制纹理开销和掉帧后的单次推进量。[正常模式继续请求下一帧](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/character-controller.ts#L701-L705)，由此不能推出待机 15 FPS。固定时间步的物理与按场景限频的绘制须分开测量。

**取舍建议**　身份、装扮和模型资源分开编码。任务事件只描述事实，角色配置把“工作”“等待”“成功”映射为本地动作意图。工作心跳保持同一动作实例。新动作从当前姿态混合，过期请求无权恢复旧姿态。上游[中性重置](https://github.com/aki-0421/coding-wife/blob/f19391d625dad609a63b2a974326b32a21dcbf4f/src/features/character/runtime/cubism-character-model.ts#L405-L424) 会停动作并写回默认参数，适合异常恢复，首幕普通转场直接这样做会有突跳风险。

## 4. 官方协议与灵栖的边界

### Codex App Server

**官方接口，未在本机发起请求。** 以下对照 [App Server 协议、事件与审批](https://developers.openai.com/codex/app-server/)、[认证](https://developers.openai.com/codex/auth/)及[非交互 CLI](https://developers.openai.com/codex/noninteractive/)。部署前用用户同意的本机 CLI 版本生成协议 schema，固定版本和测试录制样本。网页描述不保证任一已安装版本具有相同字段。

| 环节 | 文档依据 | 建议宿主约束 |
| --- | --- | --- |
| 连接 | 默认 stdio 为逐行 JSON，使用省略 `jsonrpc` 字段的双向 RPC。先 `initialize`，成功后通知 `initialized`。TCP WebSocket 标记为实验性。 | 独立子进程，无需监听端口。限制单行字节数、队列和超时，区分请求、通知、答复。诊断输出不入正文。认证交给官方流程，灵栖不读取令牌。 |
| 新建 | `thread/start` 创建会话，`turn/start` 提交一轮。 | 仅在确认草稿后创建，核对目录、模型、权限与工作区。能否恢复由线程持久性决定。首次测试用隔离副本，不能保证范围时拒绝执行。 |
| 观察与续跑 | `thread/read` 读取线程且不订阅，`thread/resume` 按 ID 恢复，后续才提交新轮次。分页历史可用 `thread/turns/list`、`thread/items/list`。 | 默认只识别自己记录的任务。服务、工作区或输入版本变化先停，不能靠标题或最近活跃项匹配。提供方不匹配不自动切换或另开分支。 |
| 进行中 | `item/*` 描述子项，`thread/tokenUsage/updated` 提供线程用量更新。 | 详情只在用户展开后展示，去重并区分累计和增量。缺少费用或额度数据就标未知。进度心跳不重新进入读书动作。 |
| 审批 | `item/commandExecution/requestApproval`、`item/fileChange/requestApproval`、`item/permissions/requestApproval` 都是服务端请求。权限仅回应所授予的子集。部分请求可收到 `serverRequest/resolved` 清理通知。 | 独立显示范围、理由、允许一次、拒绝和停止。只展示后端与产品共同允许的选项。审批与请求 ID、连接世代、线程和轮次绑定。收到清理通知或终态即撤下，无动画回调能替用户答复。 |
| 停止与完成 | `turn/interrupt` 请求取消。最终 `turn/completed` 携带状态，也可表示中断或失败。 | 先显示停止中。收齐匹配的终态和结果证据后再汇报。超时或断线先核对，不能把中断请求返回成功当成已取消。 |

**为何先选 App Server。** 首次审计需要进行中审批、停止、核对和精确续跑，共用一条双向消息通道更适合。CLI 的显式 ID 续跑与 JSON 事件适合作为无交互、预先限制权限的比较组。两种协议的字段和事件名不同，例如 CLI 的 `thread.started` 对应 App Server 的 `thread/started`。适配器内分别解析后再给本地行为层统一事件。明确排除通过界面自动输入或读取私有日志接管旧对话。

### MCP 和可替换聊天后端

**官方文档。** [Codex MCP 说明](https://developers.openai.com/codex/mcp/)和 [MCP 架构](https://modelcontextprotocol.io/specification/2026-07-28/architecture)将连接生命周期、上下文与用户授权留给宿主，服务提供工具、资源或提示。[工具协议](https://modelcontextprotocol.io/specification/2026-07-28/server/tools)用 `tools/list` 与 `tools/call` 发现和调用能力。版本必须成对核验。[2025-11-25 生命周期](https://modelcontextprotocol.io/specification/2025-11-25/basic/lifecycle)使用初始化协商，2026-07-28 版在各请求中携带版本及能力元数据。BigFatFish 的实现列举至 2025-11-25，不能据此推断已兼容新版。App Server 有独立握手规则。

**设计建议，未启用**

- 外部 Agent 想让角色点头时，才考虑把灵栖做成 MCP 服务。最多提供枚举动作、有限时长和短句，限制来源、速率与有效期。禁止动作载荷携带命令、任意路径、审批结果、伪造任务终态或向另一个任务发送消息。第一轮无需 MCP。
- 对话端只输出短文本和可选意图，没有任务执行接口。可比较本机 [Ollama Chat](https://docs.ollama.com/api/chat) 的 JSON Schema、`keep_alive` 和请求计数，与经用户授权的远程结构化输出。回环地址本身不足以证明模型在本地，需确认模型来源、离线能力和网络行为。不要在启动时加载权重，按需量测冷启动、驻留内存和首字延迟。
- 原始偏好、任务凭据和短期情绪分开保存。长期条目带角色、项目作用域、来源、确认时间和版本。选择相关片段时先按权限筛选，再做关键词和时间排序。实现明确的上下文上限、修改与删除。外部线程已收到的旧内容无法靠删本地缓存撤回。模型拒绝、格式错误、超时或被关闭时，回退到本地行为，绝不自动换付费路径。

## 5. 后续验证顺序

下面是拟议测试，**均未运行真实后端**。

1. **A02 本地演示**　在模拟任务流中注入完成、审批、取消、重复心跳与迟到的旧轮次，检查工作事实立即改变，身体继续完成这次互动，停留后只读最新事实。审批提示始终可操作。
2. **A05 协议替身**　用不联网的伪服务返回拒绝、未知审批、目录变化和中断回执，确认未授权时没有写入。再在另行授权的临时目录测试两份虚构样稿。只给执行端所需副本，报告内容交回宿主，经确认后排他创建新文件，复核原文摘要和证据位置。
3. **A06 故障注入**　以任务、检查点版本和恢复序号做本地唯一键，发送前持久化。模拟重复点击、发送后断线、重启、睡醒、切换工作区和同名任务。原服务的执行结果不明就停在待核对，单机去重无法证明服务端恰好执行一次。
4. **A07 分层计量**　先测角色单独运行，再测接通但空闲的任务后端，再测单次真实任务。计入宿主、渲染和自有子进程，并另记整机负载。一次渲染帧、一次任务通知和一次模型请求应分别计数。避免把主机 GPU 波动、模板台词或“没弹气泡”当作模型成本的证据。
