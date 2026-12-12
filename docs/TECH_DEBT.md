# 技术债与待验证事项

仅在相关整改任务中读取。由历史审查记录提炼，2026-09-15 整理；“待复核”不是断言当前仍有缺陷，执行前先查源码与复现证据。

## 已确认的边界

| 项目 | 现状与后续方向 | 定位 |
|---|---|---|
| 启动握手与数据库独占 | 已改为 `DatabaseOwnershipLock`（flock）：主应用以「能否取得独占锁」为唯一接管判据，拿不到就展示原因、重试及经确认的临时只读入口；worker 先取锁再开容器。PID 标记包含启动时间与可执行路径，拒绝复用 PID。`StartupCoordinator` 在后台执行阻塞握手与加锁，`StartupRootView` 展示进度。临时会话只读取磁盘到内存索引，迁移标记、元数据、镜像和分片修复由持久化会话处理 | `StartupCoordinator`、`BackgroundWorker.requestWorkerStop`、`DatabaseOwnershipLock`、`FileSyncService.syncFromDisk` |
| 队列文件互斥 | 已有界等待并明确失败（不再无锁执行、不再忽略 flock 返回值）；损坏区分「文件不存在」与「读不出」，隔离为 `.corrupt-*` + 从 `.bak` 恢复 + 经 `PersistenceReporting` 上报。回归见 `MemoziaTests/BackgroundTaskQueueTests.swift` | `BackgroundTaskQueue.mutate` / `acquireLock` / `recoverFromCorruption` |
| worker 调度 | 队列主循环保留 semaphore 轮询并驱动 RunLoop；接管请求在任务边界检查。改动需验证取消、续跑和主线程回调 | `BackgroundWorker.run` / `drainQueue` |
| MainActor 桥接 | `MainActor.assumeOnMainThread` 的 unsafeBitCast / precondition 是规避 executor 问题的既有取舍；替换前在受影响 macOS 上复现验证 | `Services/MainActor+AssumeOnMainThread.swift` |
| iCloud | CloudKit 容器同步配置尚未启用；本地保存成功不能视为远端同步成功 | `MemoziaApp`、`CloudSyncService` |

## 历史审查遗留，逐项复核后排期

- `FileSyncService.syncFromDisk`：顶层目录枚举、视频证据检查和镜像 stat 已移出 MainActor，镜像已双向补齐并显式保存；新增空库快速通道（`fetchCount` 探测为空时跳过两次全表 fetch）；恢复标记的探测也已并入后台批量（`probe(_:)`），消除了对账循环里每条目 3~4 次的 MainActor `stat`。**主线程阻塞已可测**：`--verify-filesync` 新增心跳探针（`mainThreadMaxBlockMs` / `mainThreadBlockedOverThreshold`）。**生产同构口径**（持久容器 + 与生产一致的分工）下基线为：200 条目单次阻塞 ≤6ms、1000 条目 ≤23ms（0 次 ≥50ms）、**10000 条目首轮 33ms / 0 次 ≥50ms（总 6.7s）与次轮 34ms / 0 次（无插入，总 2.60s）**（见 `Scripts/runtime_verify/benchmark_filesync.sh` 头部）。**结论：规模决定一切，但各规模均已达标**——≤10k 条目下单次主线程阻塞 ≤34ms、0 次 ≥50ms。归因：首轮（库空跳过全表 fetch）的阻塞来自**插入路径**（每条目一次 `folderIsPersisted` 存在性查询 ⇒ 10k 条目 ≈ 20k 次查询）；次轮（无插入）来自**全表 fetch + 字典物化**（10k 模型）。**已修：逐条存在性查询合批**为对候选集的分块查询（`persistedFolderNames`，500/批，避开 SQLite 绑定参数上限）——10k 首轮 **41.9s → 6.7s、最大阻塞 558ms → 37ms、≥50ms 82 次 → 0 次**（入库数不变、无保存失败）。**已修：镜像探测目标的构建移出主线程**——此前在主线程 `.map` 构建 10k 个 `RecordingMirrorTarget`（每条 3 个 URL，每个 URL 走一次 `resolveFolderURL` 的 `fileExists`，合计 ≈4 万次系统调用叠成一段同步阻塞），现只把 `folderName` 字符串带出 MainActor、在后台任务里解析并 stat（`RecordingMirrorTarget.forFolder(named:)`）；次轮 **418ms / 44 次 → 202ms / 13 次**。次轮剩余的单块是**同步全表 `fetch`**（10k 模型物化，实测 201ms，`Task.yield()` 无法切分 `fetch` 调用本身）。**注意此前记录的 148ms/10 次是 harness 假象**，由两处造成并已修掉：① 用内存容器当代理（其 fetch/save 成本与实际 SQLite 文件不同，同机同规模会报到 116ms/6 次）；② harness 曾在主线程内联执行 `TodoCountIndex` 的逐目录 stat，而生产里这步在 `Task.detached` 中。**已修：全表 fetch 分页**——按 `folderName` 做 keyset 分页（`folderName > 游标` + `fetchLimit` + 每页间 `Task.yield()`，`folderName` 一目录一条故为全序），把单次 201ms 的 `context.fetch` 拆成每页物化的量级：10k 次轮 **202ms / 13 次 → 34ms / 0 次**，条目集合与顺序无关、语义等价（`discovered`/`inserted` 计数与保存结果不变；总耗时 2.60s 略高于整表 2.46s，为分页开销）。**写方向也已可验证**：`--verify-filesync` 支持 `--db <dir>`（落在隔离目录的持久容器，多次运行共享同一份库），且 CLI 退出前显式 `flush` 镜像写入器（`FileSyncService` 自身不 flush，应用侧由退出流程、worker 在 drain 末尾 flush）——已验证「删掉 summary.md → 再对账 → 按库内容补写回来」。**已试并否决：把深度修复延后到首屏之后**（曾加临时阶段开关，实测后已回退，生产仍为完整对账）。拆分会多一次全表 fetch（总耗时 +16%），而修复循环原本每 20 条的 `Task.yield()` 还起到主线程让出作用；在阻塞源头（见上：全表 fetch 而非修复）认清之前，这条路收益为负。全表 SwiftData 物化本身已用 keyset 分页解决（见上），**未做** ModelActor 迁移；仍留在主线程的是逐条关系访问与插入路径：对账里「库有转写」分支会读 `recording.segments`（每条一次关系 fault），插入路径按条写库。本次 10k 语料不含转写，故未触发 segments fault；**含大量转写的库需另测**，如出现单块回升，优先把该分支改为按需/批读取，其次才考虑整体迁入后台 ModelContext（需跨上下文合并与插入路径的一致改造）。
- `RecordingListView`：待办数量索引已由「每次数据源变化/待办通知都全库解密解析」改为按 `todos.json` mtime 的增量对账（`EntryTodoCount` / `TodoCountIndex`，未变化目录复用缓存）。`.todoDocumentDidChange` 现携带文件夹名（`TodoDocument.postDidChange`），`TodoScanRequest` 合并未提交的目录变更，保留尚未完成的全量对账请求。增量对账由 `TodoCountIndex.reconcileChanges` 重读这些目录，即使文件修改时间未变也刷新计数。条目成员变化时重建原生 List，避免只重建月份分组造成旧行叠影；标题和状态变化保留现有列表。结构变化后的大库滚动位置、总结预览的计算和隐藏状态观察的开销仍需实测。
- `EntryMirrorStore` 支持合并写入，`writeNow` 可取消，默认超时 30 秒。退出时即使调用方已取消，`flush` 仍按间隔等待写入，避免空转。默认等待上限仍为 10 秒，超时记 fault 后继续退出，长转写（数十 MB JSON）在极慢磁盘上仍可能截断，评估按剩余量动态放宽或分片写入。
- `SpeakerDiarizationService`：音频解码和簇精修已补取消检查，sherpa-onnx 单次 native 推理仍不可中断；超过 30 分钟或估算 256 MB 的音频**已按 8 分钟 + 30 秒重叠分段**，残余项是「单段推理不可取消」（取消需等当前分段结束）与分段身份合并的内存峰值仍需继续量测。
- `MarkdownView`：流式总结由 `StreamingMarkdownView` 合批解析。行内富文本缓存同时限制条数和估算字节数，超长文档的首次布局和滚动帧率仍需实测。
- `TextFindReplace`：查找输入经防抖后在后台匹配，同一批结果内导航只更新上次和当前匹配的颜色。长文首次批量高亮和定位编辑器时核对全文的开销仍需实测。
- `RecordingDetailView`：播放进度定时更新是否导致整个详情树重算，评估播放器子视图隔离。
- `OverlayAnnotationView`：`dirtyRect` 局部重绘与冻结图烘焙，需肉眼确认标注正确性与拖拽帧率。
- 菜单栏定时器保留 `.common` RunLoop 模式及 MainActor 跳板；优化时须验证菜单展开期间仍更新。
- iOS 支持已整体取消：主应用与测试均为 macOS 单平台，iOS Share Extension 与 App Group inbox 链路已删除，不再需要双平台构建验证。
- 测试：旧报告中的失效模型枚举与不可构造 WriteConfiguration 断言已有后续修改，不再认定测试 target 必然不能编译；以实际 `xcodebuild test` 结果判断。

## 2026-12-12 说话人回填、流式还原与失败记录

在同一台 Apple Silicon Mac 上，用 Swift 6 和 `-O` 分别编译改动前后的相关函数。耗时测试各跑两组，每组预热一次，再取五次测量的中位数。下表列出两组中位数的范围。数据均为合成样本，未计入模型推理、网络传输或界面绘制。

| 场景 | 修改前 | 修改后 |
|---|---:|---:|
| `applySpeakerAnalysis` 为 12,000 段转写匹配 12,000 段按开始时间排序的说话人记录 | 188.4–195.4 ms | 0.48–0.51 ms |
| `PIIScrubService` 用 500 个占位符映射还原 35 次约 3,100 字的流式正文，计入查找表构建耗时 | 23.3–29.2 ms | 2.34–2.48 ms |
| `FailureNoticeLedger` 登记 50 万次相同的失败场景，独立进程峰值常驻内存 | 25.17 MiB | 5.47–5.48 MiB |

说话人测试每隔 1.2 秒生成一条转写，七位说话人轮换，其中一位命中声纹姓名。两版的标签校验值相同。片段大量嵌套时仍可能需要逐段比较，乱序输入保留原来的比较顺序。[回归用例](../MemoziaTests/DiarizationSegmentationTests.swift)还覆盖等长重叠和时间回退。

流式测试每次还原两个占位符，正则已预热。另对比了 2,041 组包含转义、全角括号、截断和异常占位符的输入，两版输出一致。失败记录测试使用 `getrusage` 读取进程峰值，包含 Swift 运行时开销。两版的总次数和最近一次场景一致。

## 2026-12-12 文本处理与镜像写入对照

同一台 Apple Silicon Mac 上与 `ea8fc24` 对照，使用合成数据。解析和高亮测试用 Swift 6 的 `-O` 编译，每组测 5 次取中位数，前后各做两组。结果只覆盖表内操作，不含窗口绘制与滚动。

| 场景 | 修改前 | 修改后 |
|---|---:|---:|
| `parseBlocks` 解析 16,000 行中英混排的单个长段落，合并软换行 | 257–258 ms | 47–48 ms |
| `NSTextView` 中已有 2,000 处匹配，连续定位编辑器并更新高亮 30 次，不含首次高亮 | 62–63 ms | 7.5 ms |
| `InlineTextMemo` 依次存入 384 个约 128 KiB 的不同纯文本段落，独立进程峰值常驻内存 | 132.5–132.7 MiB | 21.1–21.4 MiB |
| `flush` 调用方已取消，模拟一项写入被阻塞，等待上限 300 ms，单次测量进程 CPU 时间 | 304 ms | 6.2 ms |

缓存测试单独编译 `InlineTextMemo`（`-O`），前后各启动两次进程，以 `getrusage` 读取峰值。8 MiB 是行内缓存的估算预算，进程峰值还包含运行时和临时对象。

镜像测试使用 Debug 编译，两次实际等待均约 300 ms。超时时均报告一项待写，解除阻塞后均能完成。另将 1,200 组 Markdown 输入分别按两种软换行设置解析，前后 2,400 份块结构的调试输出逐字节一致。

## 2026-11-26 本机回归记录

| 场景 | 实测结果 |
|---|---|
| 长转写冷恢复 | 同一台 Apple Silicon Mac、Release、临时 SQLite 库。一份 1 小时合成 WAV 配 3,000 段时间戳和空正文，两次冷恢复的主线程最长停顿从 1,768–1,803 ms 降到 2.14–2.64 ms，总耗时从 1.99–2.03 s 降到 1.06–1.07 s。改动后的可执行文件使用临时本机签名。 |
| 重复对账 | 自动基准在首次和重复对账后分别查询 SQLite，两次都得到 1 条录音和 3,000 个关联片段。首次和复跑分别插入 1 条、0 条录音。[可复跑基准](../Scripts/runtime_verify/benchmark_long_transcript.py) |
| 搜索和图片 | Debug 下 32 条录音共 3,200 段合成文本，首次查询约 164 ms，随后三次约 9 ms。6,000 × 4,000 PNG 的完整解码位图为 91.6 MiB，按 1,024 像素预览时为 2.67 MiB，按每行字节数乘以高度计算。 |
| 原生泄漏 | 同一 sherpa-onnx 模型连续处理八段 4 秒静音，旧包装器的 `leaks --atExit` 对照为 8 处、256 字节，改用显式释放后为 0 处。 |

原生侧边栏测试核对了增删条目时的行数、列表实例与选择。合成音频测试核对了慢磁盘时的缓冲上限、轮转顺序和实际 CAF 样本。测试宿主缺少麦克风授权，真实设备断流恢复与持续录音仍需在已授权机器上测量。[回归用例](../MemoziaTests/ProcessingReliabilityTests.swift)

## 回归场景（按改动选择）

1. 录音中静音、切换/拔出设备、分片轮转、睡眠唤醒后继续；停录混音可播放且双轨对齐。
2. 在隔离测试数据上模拟录音/合并中断；恢复成功，无法读取的音频及无分片可重建的损坏原件不被误删。
3. worker 转写中启动主应用：交接、剩余队列续跑、异常终止、双实例、队列清空退出；单独覆盖 SIGTERM 无响应分支。
4. 本地模型加载/卸载/取消、门闸排队取消、1–2 小时分离的内存峰值；不将分块读取误当成零整段样本内存。
5. 三个以上大音频同时云转写：临时分片不串台；请求退避中取消后不继续发送。
6. OCR 降级、连续截图、马赛克拖拽；词典保存/删除后更新、过期扫描不覆盖新扫描。
7. 菜单栏录音状态在刷新周期内变化；磁盘检查经历 tick 漂移或唤醒仍执行，低磁盘止损走正常保存流程。
8. Keychain / 加密 / 数据库写入失败：有可见告警，读旧明文与密文行为正确，日志不泄露正文或密钥。

自动化覆盖入口见 [构建与运行](wiki/13-构建与运行.md)。历史语法/类型检查结果不作为当前构建、签名或真机验证证据。
