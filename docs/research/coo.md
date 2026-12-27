# Coo 能承载灵栖的第一幕吗？

2026-12-28，V0.1。结论适用于下列固定版本。只读公开文本，未启动 Coo、Cortico、补丁或 Live2D，未下载贴图、模型和 SDK 二进制，未访问用户的安装或数据目录。本轮能重复验证的是源码的身份、字段和调用位置。下文把运行效果、流畅度和耗电列为待测项。

| 证据基线 | 本次用途 |
| --- | --- |
| [Coopanion v0.2.31](https://github.com/Pal-AI-Lab/Coopanion/tree/69cf192e01925ef830343c55ac7a77dcc3aee13b) · [桌宠 World 0.2.0](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/package.json#L1-L44) | 窗口、形象 API 2、World API 6、事件和帧调度 |
| [该版本固定的 Cortico 子模块](https://github.com/Pal-AI-Lab/Cortico/tree/70d4be946119ba896eead05bf225c64e4948c9f6) | 核对附加 World 拿到的对象，以及能否调用另一个 World 的动作 |
| [FXYXL 大肥鱼标准版 1.14.60](https://github.com/FXYXL/dafeiyu-coo-figure/tree/10076eb96517551ce80d1862e0743a9eb6a2b55c) | 清单、Live2D 后端、宿主补丁文本。HD 1.6.29 仅见[版本表](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L29-L42)，未另行取包 |

## 选型摘要

**保留 Coo 的自制形象包路线做对照。现成大肥鱼包的完整体验有已知的 Mac 障碍，独立宿主值得做小规模实验。** 纯本地的「读书 → 戳 → 抚摸 → 停留 → 按模拟结果收尾」有足够的公开接口可试。真实任务接入另有两道关，须能在没有模型转述时向身体送达最新状态，也须有独立、即时、可拒绝的审批通道。目前未从普通附加 World 的公开契约证实两者。单凭缺少一个动作、没有压测数字，均不足以永久淘汰 Coo。

| 立项验收 | 直接证据及判断 | 还应如何证伪 |
| --- | --- | --- |
| A01 离线手势 | 页面确实转发带坐标、时间的主键按下、移动、抬起、取消。自写 body 可以在本地仲裁。现成形象的右键交互需要补丁。 | 净环境不配模型，禁外连，关闭触摸上报，记录 30 次真实点击、划动及拖动的误分和可见反馈 P95。 |
| A02 打断和结果 | 形象可自己决定姿态与保持时间。宿主动作会排队，状态只有活动类别。仅依靠这两条输入无法证明任务已完成。 | 两轮同名模拟任务交错，审批在身体忙时到达。检验首次提示、旧回调、重连后的最新事实，确认无错误复读。 |
| A04 透明和边缘 | 宿主有圆集命中、穿透、舞台边界和可选窗口几何。Mac 整窗切换存在时序风险，默认 kit 限制位置。 | 左右两侧露眼、扶边、遮住近腿。用下层测试按钮检查发丝间隙、快速扫入即点、拖动取消、隐藏/恢复和完全穿透。 |
| A07 调度与成本 | 读到静止 30、默认活动 60、隐藏 10 次/秒推进且不要求画身体。无推理与无联网要分开验收。 | 固定供电和缩放，每场景 10 分钟，以整个进程组测 CPU、GPU、内存、能耗、绘制次数和对外连接。只统计主进程会漏掉渲染器。 |

## 1. 公开接口能做什么

**源码。** 应用装配 Cortico bot 和桌宠 World。World 在本机提供 [HTTP、WebSocket、装扮和形象资源](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/server.ts#L1-L25)，Electron 创建[透明置顶工作区窗口](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/host/electron-main.cjs#L413-L446)。页面管理气泡、动作队列与命中，身体运行在独立 iframe。导入时[校验清单版本、资源路径和选项](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/packs.ts#L325-L354)。[工厂契约](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/figure-frame.js#L11-L44)要求 `step`、`layout`、`do`，还可实现 `pointer`、`set`、`move`、`setScheme` 等。[实际分发代码](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/figure-frame.js#L103-L140)允许形象自行控制绘制、姿态混合和触摸响应，默认 kit 可选。

- [官方形象包指南](https://coo.palailab.org/guide/make-figure/)承诺从 manifest/API 2 起保持兼容。换包时保持旧选项和动作 ID。清单声明 `needs: ["windows"]` 才启用附加窗口几何输入。屏幕边缘实验只用 `W/H/floorY/S` 即可，避免获取其他窗口的信息。[契约说明](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/figure-frame.js#L14-L24)还指出 macOS 不提供前台窗口标志。
- [实际 CSP](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/server.ts#L352-L362)把导入包的 fetch 目的地限制在该包目录，内置包不开放连接。形象不能直接连灵栖的本地任务服务。消息由宿主[筛选、限制触摸类型与输入时窗](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/body-host.js#L127-L155)，[页面仅处理约定事件](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L563-L579)。不把目录轮询、接管桌宠 WebSocket 或修改安装包作为扩展方案。
- [官方扩展指南](https://coo.palailab.org/guide/make-extension/)说明 World 和供应商插件运行于核心进程。[WorldContext](https://github.com/Pal-AI-Lab/Cortico/blob/70d4be946119ba896eead05bf225c64e4948c9f6/src/world.ts#L30-L50)暴露部署目录及密钥接口，权限显著高于沙箱形象。安装扩展前应把它视为可信代码。灵栖常规角色包不需要此权限。

### A01 · 先区分动作、事件和模型请求

[指针路由](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L2715-L2779)将舞台坐标与事件时间传给 body，主键在形象上按下后捕获指针。默认 kit [按住移动超过 6 个舞台像素转拖动，未按住在身体上累计移动超过 320 才算抚摸](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/kit/body.js#L879-L898)，[短按分支阈值 400 ms](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/kit/body.js#L926-L946)。它没有按灵栖所需的头部轨迹和意图划分手势。自写 body 可根据首次命中区、方向变化、累计路径和离开距离锁定一种手势，取消时不补发轻戳。

| 配置或动作 | 源码所示后果 |
| --- | --- |
| 默认桌宠 World | [默认值](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/config.ts#L338-L369)开启触摸上报，戳击可唤醒 bot。相同种类和部位在 [2500 ms 窗口](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/world.ts#L98-L101)合并，计数并推迟发送。视觉反馈不应等待这个计时器。 |
| `touch.wakeOn = "none"` | [唤醒判定](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/config.ts#L111-L121)为假，但[发送分支](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/world.ts#L1600-L1620)仍可能把触摸以 `piggyback` 附带给以后的一轮。 |
| `worlds.desktop-pet.touch.enabled = false` | [onTouch 提前返回](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/world.ts#L1575-L1597)，不再把新的触摸交给这条 World 处理链。此开关与页面下发指针分离。建议自制包还应只在本地处理，不额外 emit 触摸，避免碰到关闭前积压的事件。 |
| 全新部署，未配置可用模型 | [启动代码](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/core/companion.ts#L557-L593)暂停事件总线并继续启动。该分支没有停掉独立的统计模块，[默认配置](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/core/companion.ts#L493-L500)开启统计，[统计实现](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/core/telemetry.ts#L216-L226)有独立定时器。按[上游隐私说明](https://coo.palailab.org/guide/privacy/)，另有更新查询等联网，关闭统计也可能发送一次关闭事件。 |

**判断。** 源码支持在自制形象里做零推理触摸。整机零外连、首次引导能否完全跳过、低延迟均未验证。评估应区分本地回环、统计/更新、模型推理，不能拿没有登录来替代流量测量。

### A02 · 视觉提示能否充当任务总线

1. [StatusTracker](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/status.ts#L12-L21)把活动表示成读写、思考、等待等类别。进入 [idle 会清空](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/status.ts#L70-L90)。[页面只把 kind 或 null 送给身体](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L1705-L1713)，且[相同值不再转发](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L556-L561)。没有任务 ID、轮次、结果或终止原因。因而可用于「看起来在读」，不可作为审批、完成、失败或取消的证据。
2. [pet_act 注册](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/world.ts#L2342-L2355)在桌宠 World 给 Core 的工具表里。[处理器](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/world.ts#L2539-L2548)按词表过滤，发送后给出回执。页面[追加动作](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L535-L542)，[等上一词到期且身体不忙再取队首](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L592-L605)。收到回执不能证明动作可见。若将每秒的读书心跳都送入队列，互动结束时队首可能仍是旧的读书姿态。[done 只比较词名](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L574-L579)，同名新旧实例另需在 body 内做代次检查。
3. [普通 WorldHost](https://github.com/Pal-AI-Lab/Cortico/blob/70d4be946119ba896eead05bf225c64e4948c9f6/src/core/types.ts#L720-L789)支持推送事件、队列管理和读取存储等操作。与构造时的 WorldContext 一并核对，在这两份契约中均未发现直接取得另一 World 实例或调用其工具的接口。模型可以选择工具，无法保证无模型时实时转发。**不能据此断言上游所有嵌入方式都不可能。**
4. 若自行装配桌宠，确有[onCreate 回调](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/definition.ts#L89-L107)可取实例，[Coo 自己也这样做](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/core/companion.ts#L463-L474)。能通过 [dialog 的 actions 或 confirm](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/world.ts#L1459-L1496)尝试特定动作和私有回答。confirm 在隐藏时不可用，还会经过页面的对话队列。自行装配会引入更多宿主代码、生命周期维护和许可核查，不能假定普通插件自动拥有同等能力。

**可复用设计。** 让任务存储保留一个带任务 ID、版本、终态和证据的最新快照，另设即时审批界面。只把去重后的表现意图送给 body。即使将来出现公开的跨 World 调用接口，也要验证忙时积压、过期和隐藏窗口下的审批。第一幕的本地脚本可先在形象内部模拟四种结局，这只验证表演。

### A04 · macOS 命中和边缘

[布局过滤](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/body-host.js#L60-L90)先裁到舞台，再要求点同时落在包围框和至少一个命中圆内。透明发梢、两腿间的空隙可能被粗圆覆盖。页面依靠移动消息并以[非 Windows 默认 100 ms 的光标报告](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/host/electron-main.cjs#L49-L55)兜底，[主进程转为窗口坐标](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/host/electron-main.cjs#L464-L481)。macOS 不走 [Linux Wayland 专有输入形状](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/host/input-shape.cjs#L13-L18)。[页面每 500 ms 续租](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L2605-L2626)，[主进程按 1500 ms 租期、可见性及穿透锁切换整窗接收](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/host/mouse-lease.cjs#L30-L61)。100 ms 是补充轮询周期，无法推导出实际点击延迟。开启穿透仍有[编辑、确认、菜单、拖动等临时例外](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L198-L220)。

默认 kit 会[把非拖动、非空中角色限制在可用位置](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/kit/body.js#L446-L453)。在自写 body 内可把支点保留在界内，通过分层绘制或裁剪身体，眼睛先露、肩部随后、手贴边，缩小命中圆到可见部分。未验证宿主对动态边缘裁剪的效果。抱指针只需以视觉目标做预判，离开或快速移开即松手，检测不到两条可独立控制的手臂就改为挥手。

### A07 · 功耗风险和一个容易漏掉的时钟问题

- [默认窗口参数](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/src/config.ts#L338-L345)与[实际调度](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L3097-L3166)配合使用。[静止 30 FPS](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/frame-loop.js#L15-L27)，活动默认 60，锁帧时两者共享设置。[隐藏 10 Hz](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/pet-app.js#L3086-L3090)，仍步进指令和身体，传给 body 的 draw 为假，是否跳过绘制取决于实现。页面还关闭了 Electron 的后台节流。自制包可以减少昂贵的绘制，但单靠包不能控制整个宿主的唤醒次数。
- [外部 Live2D 后端](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L4804-L4819)在 draw 内取墙钟差，把每次累积的时长限制到 50 ms。**理论推算**，若每秒仅调用 draw 12 或 15 次且无额外补步，clockT 每秒最多前进 0.60 或 0.75 秒。直接限帧可能令动作变慢。建议交互期限用单调时间，模拟使用有上限的小步长，绘制单独降频，唤醒后重新读最新任务状态。
- [贴图探测和 WebGL 画布](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L106-L130)区分 1024² 与 2048²。按单个 RGBA8 色面估算分别为 4 与 16 MiB。还可能有多重采样、纹理、mipmap、遮罩、解码副本及合成层。上游[压缩包估计值](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L29-L42)与真实驻留内存不可混用。此处没有 GPU 利用率、续航或温度实测。

## 2. 同名角色有两种完全不同的身体

[Coo 内置 whale](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/whale/figure.json#L1-L24)是二头身分件形象。其[自有 rig](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/whale/figure.js#L1-L39)做部件变形、头发等弹簧及动态脸部纹理。[默认 kit 的自主行为](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/kit/body.js#L417-L428)有加权选择、跳过上一次非等待动作、随机停留和预先决定坐下后是否打盹。[眨眼与视线](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/web/kit/body.js#L452-L477)也由本地时间驱动。可借鉴这些行为规则，无法用这套身体证明 Cubism 支持程度。

外部标准版 [figure.json](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/figure.json#L1-L19)采用 API 2，[入口](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/figure.js#L7-L28)自带修改版 kit，引入 Cubism Core 和 Live2D 后端。与 Coo 公开清单版本相符。**未验证 Mac 能否无补丁加载或正确显示。** [上游安装说明](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L44-L71)将完整功能绑定到 Windows、Node.js 24+ 和 9 个宿主源码文件上的 39 处补丁，作者提及的验收宿主为 0.2.30。与当前对照版本有差异。补丁文本确实要求[放行右键并传按键](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/tools/patch-host-internal.mjs#L638-L650)、[扩充触摸事件](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/tools/patch-host-internal.mjs#L75-L87)及[改变宿主动作用队列的方式](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/tools/patch-host-internal.mjs#L405-L435)。不在用户的 Coo 上执行。

| 能力 | 该版本证据 | 灵栖的处理 |
| --- | --- | --- |
| 体型、服装、部位 | 清单计得 8 个选项轴、138 个词条和 [9 个部位名](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/figure.json#L254-L317)。[作者说明](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L224-L239)把衣服和体型映射到 Clothes1、Clothes2，默认约六头身。 | 轴与人格分开。部位名只表示可上报的语义。[实际命中区](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L4409-L4455)依赖可绘制部件和几何退路。词条数不能当作独立动作数。 |
| 眼神、眨眼、摸头、口型 | [眨眼参数回退](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L267-L279)，[口型与表演期视线权重](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L3788-L3853)，[眼球、头角、受抚摸时的弹簧与重心](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L3944-L3998)。 | 有实现参考。使用真实模型前需验证正负方向、幅度、松手后能否回到原阅读目标。 |
| 动作混合、呼吸、头发、衣摆 | [保留基准，再写动作与表情](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L4846-L4876)，[物理求解和腿部增益](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L5012-L5033)，[后置通道](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L5057-L5061)。 | 按参数标明基准、可叠加层、物理输入和输出。注意与[README 的旧说明](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L282-L293)有差异，当前 [applyBodyFollow](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L1250-L1253) 和 [applyIdlePhysics](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L1381-L1387) 入口都直接返回。运行效果及物理链数须另测。 |
| 挡手、翻页、抱指针 | [Movement1/2/3 互斥](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L1390-L1408)，[手势参数实例](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/backends/live2d.js#L4138-L4155)，[作者明确手臂缺少多关节骨骼](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L353-L359)。 | 可先试举手、侧身、视线扫读。没有确认左右手可分别持书、翻页或夹住任意目标。补画书本、前后掌、袖口和遮挡层，取得左右肩肘腕或等效网格绑定后再验。 |
| 探头、攀爬 | 词表的 [peek](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/figure.json#L912-L926)表示侧倾靠近。腿部代码放大物理输出，未见以独立落脚点验证的攀爬。 | 先做半身探头。完整攀爬还需稳定抓点、左右腿独立曲线、换边及前后遮挡，先检查授权模型的绑定再决定是否重制。 |

## 3. 许可与重评条件

- [Coo 仓库许可说明](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/README_zh.md#L368-L372)和[桌宠 World 的 package.json](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/package.json#L1-L12)标示 AGPL-3.0-or-later。Cortico 基础框架另列为 MIT。[内置大肥鱼声明](https://github.com/Pal-AI-Lab/Coopanion/blob/69cf192e01925ef830343c55ac7a77dcc3aee13b/packages/cortico-world-desktop-pet/THIRD_PARTY_NOTICES.md#L26-L33)单列原设溟月（上善无形）、二创参考 ZipZipPipe 及厂商标志，贴图不在该 AGPL 范围内。
- 外部包[作者说明](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/README.md#L10-L14)署名神宫凉子，列明非商业衍生、公开署名、禁止转发 PSD 和二次销售等边界。清单另写个人测试。[组件清单](https://github.com/FXYXL/dafeiyu-coo-figure/blob/10076eb96517551ce80d1862e0743a9eb6a2b55c/LICENSES.txt#L7-L41)分别列出 AGPL 的后端、kit，Live2D Open Software License 的框架、Proprietary Software License 的 Core，Apache-2.0 的 SoulLink，模型及美术另计。未取得单独的再分发确认。此处做来源登记，任何发布需按实际用途复核。
- **重评 A 的触发条件**是可用官方契约提供零推理的任务状态桥和独立审批，或产品只需纯本地形象。届时先用自制无补丁的 API 2 测试包跑 A01/A02/A04/A07。无法消除宿主限制时，继续比较原生小窗口。只在角色绑定不足时优先改模型或降级动作。

## 4. 重跑只读核查

[check.py](../../experiments/coo-check/check.py)只依赖 Python 3 标准库。已有同版快照时只运行最后一行。首次复现时下列可选 curl 步骤会匿名取回 18 份固定提交的源码或清单文本，仅写入新建临时目录，无模型、贴图、安装或执行上游程序。脚本输出的 curl 配置包含相对路径，请保持在新建的临时目录内使用。

```sh
snapshot="$(mktemp -d)" &&
python3 experiments/coo-check/check.py --curl-config > "$snapshot/sources.conf" &&
(cd "$snapshot" && curl -q --fail --silent --show-error --create-dirs --parallel --parallel-max 5 --config sources.conf) &&
python3 experiments/coo-check/check.py --snapshot "$snapshot"
```

2026-12-28 实际运行结果如下。另用临时伪造的第一份源文件测试，脚本以状态 1 中止，未继续核对。Git blob 仅用于比对固定内容，搜索位置和接口名不替代控制流审阅。

```text
固定源码 18 份，Git blob 一致。以下仅核对文本位置。
沙箱与输入 server:359 frame:131 page:2767 patch:640
触摸与后台 config:367 world:1576 app:499
状态精简 status:78 page:1708
动作排队 world:2347 page:600
宿主接口 assembly:155 context:31 host:721 world:1465
命中与穿透 body:89 mouse:48 shape:16 main:54
帧调度 loop:20 page:3088 config:342 renderer:4816
形象包 1.14.60 API 2 选项轴 8 词条 138 部位 head,face,hand,chest,belly,skirt,legs,tail,body
WorldHost 直接声明的方法 pushEvent, pushDeferred, pushCandidate, drainPendingEvents, withdrawPending, promotePending, blob, blobAsync, reportUsage, llmStalls
WorldContext 直接声明的方法 secret, storeSecret, persist, restart
```
