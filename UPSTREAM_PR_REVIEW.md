# FineTune 上游未合并 PR 评估（2026-12-10）

- **上游**：ronitsingh10/FineTune
- **上游 main**：`2285279`（v1.9.0）
- **你的 fork**：`4dddd12` = v1.9.0 + 4 个自有提交
- **范围**：上游当前全部 **60 个 open PR**（抓取时间 2026-12-10）
- **结论口径**：不是“上游合不合”，而是“值不值得进你的 fork、代价多大”

> 你的 fork 相对上游多了 4 个提交：中英文本地化（`7e41d18`）、移除 Sparkle（`9451a5f`）、移除捐赠/作者链接（`b263008`）、切换输出设备快捷键（`4dddd12`）。因此：中文/英文 i18n 类 PR 一律重复；碰 `UpdateManager`/Sparkle 的 PR 不适配；PR 新增的 UI 文案默认只有英文，想保持全中文要往 `Localizable.xcstrings` 补 key。

## 先看结论

- **真正值得动手的约 19 个**（A 组 8 个 + B 组 11 个）；其余 41 个中，27 个不建议，14 个是“功能取舍”。
- **如果只挑 5 个**：`#488`（静音/多实例）、`#479`（嵌套 Helper + 单声道无声）、`#503`（重连路由）、`#445`（URL 音量/HUD/DDC）、`#407`（失焦提交百分比）。这 5 个都是小而明确的正确性修复，带测试或真机验证，且与 fork 无文本冲突。
- **最值得但需要你拍板的三件事**：`#500`（输出选择改为跟随 macOS、优先级 opt-in）、`#401`（App 分组）、`#476`（本地控制 API）。
- **大功能不要当“合并”看**：AU 宿主（`#431`，3.5k 行）、虚拟声卡（`#310`，需装 driver）、Sonos（`#504` 的一部分）都是移植/维护项目，不是一次 merge。
- **6 个本地化 PR 全部跳过**（`#444`、`#451`、`#420`、`#386`、`#329`、`#328`）。fork 已有中英文；`#451` 的 pt-BR 还叠在 `#444` 的 zh 分支上，31 处冲突。
- **互斥簇别全合**：弹层定位（#446/#494/#499）、重连（#314/#478/#503/#504）、通话（#311/#413/#482）、Loudness（#303/#423）、AU（#305/#431）、声道/pan（#392/#454/#470/#397）、输出策略（#227/#500）——每组最多选一个方案。

## 方法和边界

- 抓取了 60 个 open PR 的标题、描述、提交列表、逐文件 diff。
- 每个 PR 都与 `fork/main` 做了 `git merge-tree --write-tree` 冲突检测（不是 GitHub 页面上的 mergeable 字段），并检查了 PR 两两之间的冲突。
- 逐 diff 审阅；4 个子代理分主题审查，关键结论我复核过。
- **没有执行 `xcodebuild`**：文中“有测试”指 PR 自带测试，不是已经在 fork 上跑过。真正合并时，每一批都要在 fork 上 build + test。

---

## A. 建议直接合并（8 个）

| # | 作用 | 合并注意 / 风险 |
|---|---|---|
| [#488](https://github.com/ronitsingh10/FineTune/pull/488) | 无 bundle 的可执行文件 / 同一应用多实例：行名空白、行 ID 重复、静音点错进程 | 8 文件 +165/−52，2 个测试文件。空 bundleID 视为缺失；rowID 改为 persistenceIdentifier#pid；静音 tap 也做健康检查；setMute 先确保 tap 存在。无冲突。裸可执行文件会换一个新的持久化 key（旧共享 "" 设置丢失，可接受）。 |
| [#479](https://github.com/ronitsingh10/FineTune/pull/479) | 嵌套 Helper .app 归并到父应用；输入峰值扫描所有声道（修 Discord 类“tap 了却没声”） | 4 文件 +86/−20，2 个测试文件。isTopLevelAppBundle 排除嵌套 .app；inputPeak 不再只扫 ch0。RT 安全，无冲突。 |
| [#503](https://github.com/ronitsingh10/FineTune/pull/503) | 最高优先级设备重连后，跟随系统默认的 app 的 tap 仍留在旧设备 | 2 文件 +536/−13（其中 496 行测试）。重连时先刷新设备音量状态；无条件确认默认并路由 taps.values；切换前预衰减；失败时用目标设备重建 tap。作者在 Focusrite 4i4 + Chrome 上真机验证。与 #478/#504 冲突；与 fork 无冲突。 |
| [#445](https://github.com/ronitsingh10/FineTune/pull/445) | URL 设置音量百分比错误（10% 变 ~32%）、软件层取消静音 HUD 显示 0%、DDC 恢复覆盖非 DDC 后端 | 6 文件 +102/−12，2 个测试文件。URL 百分比改走 VolumeMapping.sliderToGain；取消静音后重新读回音量；有非 DDC tier override 时不回写 DDC。包含 #406 的修复，合它就别合 #406。URL 旧脚本的百分比语义会变。无冲突。 |
| [#407](https://github.com/ronitsingh10/FineTune/pull/407) | 百分比输入框点击外部 / 切 app 时提交，而不是丢弃（Esc 仍取消） | 2 文件 +43/−4，6 个测试。校验抽成纯函数，点击外部、全局点击、失活都走 commit。无冲突，风险极低。 |
| [#410](https://github.com/ronitsingh10/FineTune/pull/410) | ISO 226 阈值项用错指数：应使用频率相关 αf，而不是 1 kHz 的 αr | 2 文件 +41/−24（源码只改一个标识符），固定值测试。1 kHz 恒等性保持；低频目标最多移动约 1.4 dB，是修正不是回归。无冲突。 |
| [#408](https://github.com/ronitsingh10/FineTune/pull/408) | Biquad 的 NaN 安全带只看第一帧，buffer 中途进入的 NaN 会污染后续所有输出 | 2 文件 +79/−64，对抗性测试。改为也检查 buffer 最后一帧，仍会清零输出和延迟状态；RT 安全，无分配/锁。无冲突。 |
| [#423](https://github.com/ronitsingh10/FineTune/pull/423) | 响度补偿的 boost 没有预留 headroom，低频会撞 SoftLimiter 产生削波 | 9 文件 +515/−48，4 个测试文件（223 行 headroom 测试）。按 tap 的数字化增益动态计算 preamp cut，96 点网格取峰值，一个 vDSP_vsmul 放在 biquad 前。开启响度补偿后硬件音量设备的中频会明显下降（按设计）。与 #303 重复，合它就别合 #303。无冲突。 |

---

## B. 小改 / 实测后合并（11 个）

| # | 作用 | 合并注意 / 风险 |
|---|---|---|
| [#504](https://github.com/ronitsingh10/FineTune/pull/504) | AirPlay 选择被回切 / 连接被断开、临时 UID 泄漏、crossfade 预热；另含 Sonos 本地房间控制 | 整 PR 11 文件 +1650/−24。只建议 cherry-pick 2bb7e2a（AirPlay 修复 + 5 个测试）和 409ad5d（保留 tap 路由；若 #503 已合可能冗余）；不要 ded8aa1（Sonos，1.2k 行 + 本地网络权限）。整 PR 只有 Info.plist 一处冲突。 |
| [#383](https://github.com/ronitsingh10/FineTune/pull/383) | 增加“关闭音量 HUD 但保留媒体键 / 音量步进”开关（给用 notch HUD 的人） | 10 文件 +122/−18，3 个测试文件，默认 true。注意：fork 新增的“切换输出设备”快捷键 HUD 是独立 HUD（5 处调用），需要决定是否也受这个开关控制；ShortcutsRegistryTests 有 1 处冲突；新文案需补 zh。 |
| [#344](https://github.com/ronitsingh10/FineTune/pull/344) | 外接显示器启动黑屏：部分 USB-C→HDMI 适配器被 DDC/CI 探测搞挂，加开关 | 3 文件 +45/−1，无测试。ddcVolumeControlEnabled 默认 true，支持运行时 start/stop。注意 stop() 只停探测，已建立的 DDC service 仍可能写 I2C，彻底生效可能要重启。无冲突。 |
| [#494](https://github.com/ronitsingh10/FineTune/pull/494) | 下拉面板超出窗口 / 屏幕边界（设备选择器、AutoEQ 等） | 2 文件 +96/−4，4 个测试。纯几何 helper：左对齐→右对齐→窗口/屏幕 clamp→向上翻转；只处理初次定位，不跟随 resize。无冲突。与 #446/#499 互斥。 |
| [#482](https://github.com/ronitsingh10/FineTune/pull/482) | 通话时 coreaudiod 把 FineTune 客户端压到约 0.178；持有 duck 请求让 FineTune 不被 duck | 9 文件 +383/−1，13 个测试。用 dlsym 调 AudioDeviceDuck(0.999) 成为 ducker，不改 tap/回调；默认开启。注意：依赖 CoreAudio SPI（找不到符号则 no-op）；默认开启会改变通话时其他 app 的相对音量，建议 fork 里默认关、实测再开。与 #413 冲突。 |
| [#413](https://github.com/ronitsingh10/FineTune/pull/413) | 通话 / 录音 app 在占用输入时不被 tap，修复通话声音小、对方听到回声 | 7 文件 +337/−30，6 个测试，默认开启。观察 kAudioProcessPropertyIsRunningInput；释放 tap 但保留路由，输入停止后重建；在创建入口拦截。注意：任何用麦的 app（录音/DAW/PTT）都会暂时失去音量/EQ；无 debounce，输入开关会 churn tap；未实测真实通话；与 #506 冲突。 |
| [#506](https://github.com/ronitsingh10/FineTune/pull/506) | 软件音量输出上的空闲客户端预建 tap，避免首次出声前是系统音量 / 丢 tap | 3 文件 +73/−11，1 个测试用例。tapEligibleApps 只对 idle + 非 multi + software 输出生效；UI 仍只列正在出声的 app。注意：每个 idle app 多一个常驻 tap+IOProc；作者说真机第一帧测试还没做；与 #409/#413/#502 冲突。 |
| [#396](https://github.com/ronitsingh10/FineTune/pull/396) | 采样率 / 位深变化后持续卡顿（Audio MIDI Setup、LosslessSwitcher） | 9 文件 +381/−85，8 个纯逻辑测试。所有输出加 nominal rate listener，stream 加物理格式 listener，50/150ms debounce；首次通知强制静音并重建 aggregate。注意：每次格式通知会静音 50–75ms；重叠通知可能留下 _forceSilence；未在 USB/有线设备实测。无冲突。 |
| [#347](https://github.com/ronitsingh10/FineTune/pull/347) | 全屏应用中也显示音量 HUD | 1 文件 0/−4，无测试。删掉 frontmost fullscreen guard；panel 已有 canJoinAllSpaces + fullScreenAuxiliary。注意：不同 Space 是否真能显示要实测。无冲突。 |
| [#339](https://github.com/ronitsingh10/FineTune/pull/339) | 内置音频也开放 AutoEQ / 参数 EQ（原本只在耳机口） | 1 文件 +3/−3，无测试。supportsAutoEQ 对 .builtIn 直接返回 true。注意：很多 Mac 的扬声器和耳机口是同一 device，导入的耳机 profile 可能误用到扬声器；建议改成按 data source 门控，而不是无条件 true。无冲突。 |
| [#388](https://github.com/ronitsingh10/FineTune/pull/388) | 短暂静音后短音效被 40ms 淡入截断（Steam 提示音等） | 1 文件 +31/−38，无测试。改为按 >100ms 的 IOProc 回调间隔或取消静音来重新武装 gate。注意：改了 advanceOutputGate 签名，却没改 OutputGateTests（仍传 silentSamples/silenceHoldSamples），测试 target 编译不过；hostTimeNanosScale 首次在 RT 回调里 lazy 初始化。必须先修测试和预热 timebase。 |

这几个不是“不能合”，而是合之前有明确的一件事要做：`#504` 要拆 commit；`#383` 要接 fork 的快捷键 HUD；`#388` 要修测试签名；`#413`/`#482` 建议默认关；`#506`/`#396` 要真机听；`#347` 要实测全屏 Space；`#339` 要按 data source 门控。

---

## C. 功能取舍，想清楚再动（14 个）

这些是功能，不是修 bug；合不合取决于你要不要这个能力，以及愿不愿意承担长期维护。

| # | 作用 | 合并注意 / 风险 |
|---|---|---|
| [#500](https://github.com/ronitsingh10/FineTune/pull/500) | 让 macOS 成为输出选择权威，设备优先级改为 opt-in（默认 false），解决 AirPods 重连被抢回 | 12 文件 +957/−110，35 个测试。优先级关闭时 FineTune 只跟随 macOS，不再回写默认；开启时保持旧行为。注意：默认行为大改；fork 的“切换输出设备”快捷键依赖 priority，要一起调整；与 #227 重复（别都合）。无冲突。 |
| [#401](https://github.com/ronitsingh10/FineTune/pull/401) | Wave Link 式 App 分组：共享音量 / 静音 / boost / EQ / 路由，组 VU 表 + URL scheme | 13 文件 +1951/−197，2 个测试文件。设置持久化后 fan-out 到现有 per-app setter，不改 RT。注意：popup 大改，新增文案未本地化；功能大、长期维护成本高。无冲突。 |
| [#476](https://github.com/ronitsingh10/FineTune/pull/476) | 本地控制 API：Unix socket 暴露 app 音量 / 静音 / 路由、默认输出、输入，供硬件控制器使用 | 26 文件 +3097/−33，37 个 XCTest。默认关；0700/0600、getpeereid、祖先校验、8 客户端上限、1MiB 帧。注意：3 处冲突（pbxproj/FineTuneApp/SettingsRootView）；会改 AudioEngine 路由状态和 monitor 缓存；仅在你要做控制器时值得。 |
| [#431](https://github.com/ronitsingh10/FineTune/pull/431) | Audio Unit 效果器宿主：per-app / per-device 链、预设、崩溃恢复、厂商 UI | 24 文件 +3590/−14，3 个测试文件（953 行）。第三方 AU 在 HAL 回调里渲染，链切换用指针交换 + 延迟释放。注意：第三方代码跑在实时线程；崩溃会禁用全部 AU；需要大量插件兼容测试；2 处一行冲突（去掉 updateManager）。 |
| [#454](https://github.com/ronitsingh10/FineTune/pull/454) | 每 app 单声道播放到左右两个声道（通话类 app 两边都响） | 15 文件 +448/−9，3 个测试文件。取前两个源声道平均后写左右 preferred channel，设置随 TapInitialState 持久化。注意：与 #392/#470/#397 互斥；多余源声道被忽略，不是全 fold。无冲突。 |
| [#392](https://github.com/ronitsingh10/FineTune/pull/392) | 每 app 单声道并路由到单个物理输出声道（Spotify ch1 / 演示 ch2） | 15 文件 +499/−6，3 个测试文件。新增 top 分支求和 ×1/N 到单个 clamp 声道；需要非 stacked 的 aggregate layout。注意：与 #454/#470 互斥；切换时会重建 aggregate（有可闻中断）。无冲突。 |
| [#470](https://github.com/ronitsingh10/FineTune/pull/470) | 每 app 立体声 pan（−1 左 … +1 右），渐进 stereo→mono fold + 对侧衰减 | 14 文件 +606/−26，2 个测试文件，Draft。中心路径 bit-exact，有 ramp，持久化 + URL scheme。注意：草稿；与 #392/#454/#397 冲突；#471 包含它。 |
| [#471](https://github.com/ronitsingh10/FineTune/pull/471) | 独立 profile 的 app 实例分行（Chrome/Firefox 第二 profile） | 18 文件 +806/−32（包含 #470），2 个提交，3 个测试文件，Draft。解析 KERN_PROCARGS2 的 --user-data-dir/-profile/-P，persistenceIdentifier 变成 bundleID@profile。注意：草稿；依赖 #470；媒体键仍按 bundle 级；label 可能撞名。 |
| [#397](https://github.com/ronitsingh10/FineTune/pull/397) | 每输出 L/R balance（硬件 VirtualMainBalance / 软件 DSP 增益） | 16 文件 +873/−27，5 个测试文件。硬件路径写 L/R VolumeScalar；软件/DDC 走 processMappedBuffers 的增益；音量写入后重新应用 balance。注意：硬件路径会直接写 channel volume，可能和系统/FineTune 音量打架；拖动无 ramp，有 zipper noise；与所有声道 PR 冲突。 |
| [#438](https://github.com/ronitsingh10/FineTune/pull/438) | 主列表显示已配对但未连接的蓝牙输出，点击连接并设为默认 | 4 文件 +91/−7，3 个提交，1 个 16 行测试。发现逻辑接受 Class-of-Device 音频设备；12 秒窗口内按名字匹配新出现的 CoreAudio 设备。注意：按名字匹配，重名/漂移会错；会静默改默认输出；CI 里夹带 workflow_dispatch。无冲突。 |
| [#473](https://github.com/ronitsingh10/FineTune/pull/473) | 可选蓝牙输入守卫：强制内置麦克风，避免 AirPods 掉到 HFP/SCO | 7 文件 +246/−3，8 个策略测试。唤醒/连接/默认输入/BT 采样率变化时执行，限速写入，输入选择器里禁用蓝牙。注意：只要守卫运行就固定内置麦，即使用户明确选了别的输入；比描述更宽。无冲突。 |
| [#432](https://github.com/ronitsingh10/FineTune/pull/432) | macOS 26 Liquid Glass 原生玻璃弹窗 / 工具栏 / EQ 卡，旧系统回退 NSVisualEffectView | 4 文件 +152/−44，无测试。NSGlassEffectView（26+）包一层 fallback；header 改成 ZStack 居中。注意：需要 macOS 26 SDK；浅色 15.4 的回退丢 popupBackgroundOverlay，可能回归；只在 26/27 上 smoke test。无冲突。 |
| [#499](https://github.com/ronitsingh10/FineTune/pull/499) | 冷启动菜单栏弹窗错位 + 子菜单出屏：重写 FluidMenuBarExtra 的锚定，加 PopoverPlacement | 9 文件 +727/−43，17 个测试。用 status button 的 accessibility frame 重新锚定，轮询 + 全局窗口观察；包含 #494 的屏幕边界逻辑。注意：通过 KVC/类名内省私有 AppKit/FluidMenuBarExtra 结构，系统升级可能坏；作者只在 Xcode 16.4 编译过，Xcode 26 未验证；与 #494 互斥（它更全但更重）。 |
| [#409](https://github.com/ronitsingh10/FineTune/pull/409) | 设备切换 crossfade 期间应用目标 AutoEQ、跳过全平 EQ、暴露 idle 客户端（标题写 prewarm 但没实现） | 8 文件 +103/−52，2 个测试文件。把 AutoEQ profile 穿进 switchDevice/updateDevices，让 secondary tap 带 preamp 进入；全平 EQ 直接 bypass。注意：作者自己的新测试断言 idle app *不* 预热，标题的 prewarm 并未实现；只值得 cherry-pick crossfade AutoEQ 那一段，或直接跳过。与 #506 冲突。 |

---

## D. 不建议合并（27 个）

| # | 作用 | 不建议的原因 |
|---|---|---|
| [#17](https://github.com/ronitsingh10/FineTune/pull/17) | 重画 App 图标和菜单栏图标 | 纯美术；基线落后 524 个提交，属于个人口味，没有技术收益。 |
| [#181](https://github.com/ronitsingh10/FineTune/pull/181) | 对数音量滑杆 / 显示 dB | 252 个提交前的老实现，8 处冲突；与现在 tier-aware 的设备音量设计冲突，还破坏 ShortcutsRegistry/测试调用。 |
| [#205](https://github.com/ronitsingh10/FineTune/pull/205) | Stream Deck 集成：本地 WebSocket 桥 | 常开、无认证/无 token（本机任意进程或网页可控制音量）、无测试、固定端口；#476 是更安全的替代。 |
| [#217](https://github.com/ronitsingh10/FineTune/pull/217) | 用 URL scheme 设置设备输出音量 | 直接写 VirtualMainVolume，绕过 software/DDC tier、持久化和 monitor；作者自己留了 TODO。 |
| [#222](https://github.com/ronitsingh10/FineTune/pull/222) | 主列表显示已配对蓝牙设备（旧版） | 被 #438 取代；按名字跟踪、12 秒超时，旧版还缺 edit-mode 自动选择。 |
| [#227](https://github.com/ronitsingh10/FineTune/pull/227) | 新设备连接时自动切换（opt-in） | 被 #500 取代；本身 171 个提交前，SettingsView 已在上游删除，需要 rebase。 |
| [#303](https://github.com/ronitsingh10/FineTune/pull/303) | Loudness 静态 preamp 切，防削波 | 被 #423 的动态 headroom 方案取代；静态切会整体掉电平。 |
| [#305](https://github.com/ronitsingh10/FineTune/pull/305) | Audio Unit 插件支持（原版） | 被 #431（rebase + 加固）取代；基线落后 45 个提交，5 处冲突。 |
| [#310](https://github.com/ronitsingh10/FineTune/pull/310) | 虚拟 loopback HAL 驱动，供 DAW 录音 | 需要 admin 安装 + 签名 driver，shm 0666，强制全局 128 帧 buffer，生产代码带 debug 面板；收益是极窄的 DAW 场景。 |
| [#311](https://github.com/ronitsingh10/FineTune/pull/311) | 通话时反向 boost 其他 app（+12 dB） | 被 #482 取代；近似 boost 对不上实际的 15–18 dB duck，且允许列表要长期维护。 |
| [#314](https://github.com/ronitsingh10/FineTune/pull/314) | 最高优先级输出重连后跟随默认 app 的路由（旧版） | 被 #503 取代；只修路由，缺软件增益 seed、taps.values 遍历和 preferred-source 处理。 |
| [#320](https://github.com/ronitsingh10/FineTune/pull/320) | 设置里“重置缓存”按钮，缓解长时间使用后声音损坏 | 治标不治本，测试只验证 bookkeeping 清零；还夹带 pbxproj 个人签名 churn。 |
| [#328](https://github.com/ronitsingh10/FineTune/pull/328) | 50 种语言本地化（87k 行 catalog） | fork 已有 en/zh；50 语言意味着以后每个新字符串都要 50 份翻译，28 处冲突。 |
| [#329](https://github.com/ronitsingh10/FineTune/pull/329) | 简体中文本地化 + 语言选择（codex） | 与 fork 的 i18n 重复；28 处冲突；无新行为。 |
| [#377](https://github.com/ronitsingh10/FineTune/pull/377) | 更新中文 README 文案 | 纯文档，低价值；fork 的 README 也可能自己改过。 |
| [#386](https://github.com/ronitsingh10/FineTune/pull/386) | 简体中文 + 语言切换（.strings 方案） | 与 fork 的 xcstrings 冲突/重复，且会和现有 catalog 产生重复输出。 |
| [#398](https://github.com/ronitsingh10/FineTune/pull/398) | 固定 setup-xcode action 的 commit SHA + 安全策略 CI | 个人 fork 不发布签名包时没有收益；fork 的 release workflow 也不同。 |
| [#406](https://github.com/ronitsingh10/FineTune/pull/406) | 软件层取消静音后 HUD 显示恢复音量（不是 0%） | 被 #445 完整包含；单独合会与 #445 冲突。 |
| [#412](https://github.com/ronitsingh10/FineTune/pull/412) | 8 个低垂果实 bug 的合集（popover、冷启动、HUD、DDC、Spotify tap、自动切换） | 6/8 与 #406/#407/#445/#446/#494/#499/#227 重复；无测试；只值得 cherry-pick 5341b44（tap 重建）和 fe50e2c（HUD 层级）。 |
| [#420](https://github.com/ronitsingh10/FineTune/pull/420) | 简体中文 .strings + 通知文案 | 与 fork 的 zh 重复；3 文件但改 pbxproj/AudioEngine，属于第二套本地化机制。 |
| [#444](https://github.com/ronitsingh10/FineTune/pull/444) | 简体中文 xcstrings + 复数 + 测试 | fork 已实现 en/zh（339 keys）；此 PR 304 keys，合进来会覆盖 fork 自有字符串，31 处冲突。 |
| [#446](https://github.com/ronitsingh10/FineTune/pull/446) | PopoverHost 右对齐/翻转/clamp + resize 跟随 | 被 #494/#499 覆盖；无测试；与两者冲突。 |
| [#451](https://github.com/ronitsingh10/FineTune/pull/451) | 巴西葡萄牙语本地化（基于 #444 的 zh 分支） | 包含 zh 提交，31 处冲突；pt-BR 对个人 fork 价值低，维护成本高。 |
| [#467](https://github.com/ronitsingh10/FineTune/pull/467) | 本地自动化 API（79 方法，Unix socket，Draft） | 草稿；依赖 UpdateManager/Sparkle（fork 已删），modify/delete 冲突；比 #476 大而不可合。 |
| [#478](https://github.com/ronitsingh10/FineTune/pull/478) | AirPlay 选择被回切（最小修复） | 被 #504 的 2bb7e2a 覆盖（后者有测试 + UID 泄漏修复）；若要最小改动可留作备选。 |
| [#481](https://github.com/ronitsingh10/FineTune/pull/481) | 可选“输出锁”：设备断开时静音，重连恢复 | Draft；每个 app 双 tap + 渲染回调里的 outputBlocked gate；1058 行，sleep/wake/多输出未验证。 |
| [#502](https://github.com/ronitsingh10/FineTune/pull/502) | Spotifast 中转 Soloist 时同一音频被 tap 两次（双声） | 硬编码第三方 bundle ID 和 helper 名，通用 monitor 里加特判 + 重试状态机；只对一个 app 生效。 |

---

## 互斥 / 重复对照

| 主题 | 候选 | 建议 |
|---|---|---|
| 弹层 / 菜单栏定位 | #446 / #494 / #499 / #412 部分 | 选 **#494**（纯几何、带测试、风险低）；要修冷启动错位再上 **#499**（更全，但内省私有结构、Xcode 26 未验证）。别合 #446。 |
| 重连 / AirPlay | #314 / #478 / #503 / #504 | **#503** 做通用重连；AirPlay 用 **#504 的 2bb7e2a**（有 5 个测试）。#314、#478 被覆盖。 |
| 通话音频 | #311 / #413 / #482 | 先上 **#482**（最小、隔离，建议默认关）；**#413** 实测真实通话后再考虑（建议默认关）。#311 跳过。两者有 7 处冲突，不能无脑一起合。 |
| Loudness | #303 / #423（#410/#408 独立） | 选 **#423**（动态 headroom、测试完整）；#303 是它的简化版。 |
| Audio Unit | #305 / #431 | 选 **#431**（rebase + 加固）；#305 落后 45 个提交。 |
| 本地化 | #444 / #451 / #420 / #386 / #329 / #328 | 全部跳过；fork 已有 en/zh。若一定要 pt-BR，只能手工移植 #451 的第二段，不要整 PR。 |
| 输出策略 | #227 / #500 / #412 的 auto-switch | 选 **#500**（完整、35 测试），但要接受默认行为变化；#227 太旧。 |
| 蓝牙列表 | #222 / #438 | 选 **#438**；#222 是旧实现。 |
| 控制 API | #205 / #467 / #476 | 选 **#476**（安全模型、37 测试）；#467 是草稿且依赖 Sparkle；#205 无认证。 |
| 声道 / pan / balance | #392 / #454 / #470（#471 含它）/ #397 | 最多选一个方向：**#454**（mono 两声道，最通用）、**#392**（单声道输出）、**#470**（pan，草稿）、**#397**（balance，另一维度但冲突）。四者两两冲突。 |
| HUD | #347 / #383 / #406 / #412 | #406 已被 #445 包含；**#347**（全屏）和 **#383**（开关）可都合，彼此 clean。 |

---

## 建议的合并顺序

**第 1 批（低风险、可很快验证）**

`#488` → `#479` → `#445` → `#407` → `#344` → `#383`（先接好快捷键 HUD）→ `#347` → `#494`

**第 2 批（音频路由 / 通话，需真机）**

`#503` → `#504`（只 cherry-pick `2bb7e2a`，必要时 `409ad5d`）→ `#506` 或 `#413`（两者冲突，先定一个）→ `#482`（默认关）→ `#396`

**第 3 批（DSP 音质）**

`#410` → `#408` → `#423`

**第 4 批（功能）**

`#500` / `#401` / `#476` / `#431` / `#454` / `#438` / `#473` / `#432` / `#499` —— 按需要挑，不要成串合。

> 顺序不是硬依赖，但第 1 批基本无冲突；第 2 批里 `#503` 与 `#504` 的 AirPlay commit 会碰同一个 `routeFollowsDefaultApps`；`#506` 与 `#413` 会碰同一个 AudioProcessMonitor。先合“更通用的路由修复”，再合“特化场景”，冲突会小很多。

---

## 合并时的验证清单

- **每批必做**：`xcodebuild test`（fork 的 scheme），确认没有测试 target 编译失败（`#388` 是已知反例）。
- **真机音频**：`#503` 插拔 USB/HDMI 设备；`#504` 需要 AirPlay 接收器；`#423` 用耳机听低频削波；`#413`/`#482` 打真实通话；`#506` 看首次出声前的第一帧；`#396` 用 Audio MIDI Setup 改采样率/位深。
- **fork 特有集成**：`#383` 的 `volumeHUDEnabled` 是否也覆盖 `ShortcutsRegistry` 里新增的输出设备快捷键 HUD，需要你定；`#500` 要检查和 `switchOutputDevice` 快捷键的交互；新增 UI 文案要补 `Localizable.xcstrings` 的 zh 翻译。
- **已知脆弱点**：`#499` 用 KVC/类名内省 FluidMenuBarExtra 和 NSStatusBarWindow；`#482` 用 `AudioDeviceDuck` SPI；`#431` 把第三方 AU 放进实时线程；`#476` 会动 AudioEngine 的路由状态和 pbxproj 版本号；`#438` 按设备名匹配。
- **冲突不等于合不了**：文中“无冲突”只表示 `git merge-tree` 干净；语义冲突（比如 fork 的 i18n 改了同一个 View 的字符串）仍需人工 review。

---

## 数据与局限

- 只统计 **open** PR；已关闭但未合并的 PR 不在内（按“上游没有合并”理解为 open）。
- 没有分析 review comments / maintainer 的倾向，只看代码、描述和测试；上游长期不 merge 的原因可能是产品方向，不等于代码差。
- 冲突检测是树级文本冲突；编译/运行期问题（API 改名、测试 target 不编译、SPI 不可用）另行标注在对应条目里。
- 评估是“进你的 fork 的性价比”，不是“上游应该 merge 的排序”。

---

## 实际执行结果（2026-12-10 18:50）

- 分支：`merge/upstream-prs`（基于 `main` / `4dddd12`），工作区已提交，未推送。
- 已合入 **25 个 PR**：
  - **A 组 8 个**：#488、#479、#445、#407、#410、#408、#423、#503
  - **B 组 11 个**：#344、#347、#383、#388、#396、#413、#482、#506、#339、#494、#504（只 cherry-pick AirPlay 的 `2bb7e2a`；Sonos 未合）
  - **C 组 6 个**：#500（设备优先级默认开启）、#401、#431、#432、#438、#473
- 未合入：
  - **#476**：3k 行本地控制 API 与 #500 的路由/串行化架构正面冲突，整 PR abort，需要单独移植。
  - **#409**：标题的 prewarm 未实现，只有 crossfade AutoEQ 片段有价值；与 #506/#413 冲突，本次跳过。
  - **#392 / #397 / #454 / #470 / #471**：按你的选择“声道功能全跳过”。
  - **#499**：按你的选择保留 #494。
  - **#406**：被 #445 完整包含；**#303/#305/#311/#314/#478** 等被新版本取代的旧 PR 均未合。

### 构建 / 安装

- Release 构建成功（ad-hoc 签名，`1.9.0 (38)`）。
- 已替换 `/Applications/FineTune.app`；旧版备份在 `/Applications/FineTune.app.bak-20261210-1840`。
- 新增/修改的 UI 文案已补进 `FineTune/Localizable.xcstrings` 的中文翻译（含 #473 的蓝牙守卫状态串）。

### 测试

- `FineTuneTests`：**966 通过 / 6 失败**。
- 6 个失败全部是测试写死英文、但 fork 的 i18n 在中文系统下返回中文（`Untitled`、`In exclusive use by…`、`24-bit PCM`），属于测试断言问题，不是功能回归。

### 实机 UI 验证（agent-desktop）

- 菜单栏弹窗可打开；设备选择器从右侧触发时完整显示在屏幕内（#494 生效）。
- 已配对蓝牙设备出现在主列表（#438）；每行有 FX 入口（#431）。
- 设置四页正常：通用 / 音频 / 快捷键 / 关于；音频页可见蓝牙音频质量、通话时跳过 App、通话期间保持音量、输出设备优先级、DDC 开关（全部中文）。
- 快捷键页可见音量 HUD 开关（#383）。
- 系统“设备控制与数据访问”授权框已弹出并完成过一次认证，但列表里的 **FineTune 开关仍显示关闭**；媒体键/全局快捷键需要手动在 系统设置 → 隐私与安全性 → 设备控制与数据访问 中打开 FineTune，然后重启 App。
