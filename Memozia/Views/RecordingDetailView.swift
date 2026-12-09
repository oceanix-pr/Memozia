import SwiftUI
import AVKit
import SwiftData
import os.log
#if os(macOS)
import AppKit
#endif

/// AVPlayer 的 Observable 包装器，驱动 SwiftUI 更新。
/// 复用同一个 `AVPlayer` 实例并通过 `replaceCurrentItem(with:)` 切换条目，
/// 并在卸载/销毁或底层文件即将被清理时显式解除 `AVPlayerItem`，避免 CoreMedia
/// ReadScheduler 在播放器析构或文件被删除后仍执行预读回调。
@MainActor
@Observable
final class AudioPlayerState {
    var isPlaying = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    private(set) var currentURL: URL?

    @ObservationIgnored let player: AVPlayer
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var durationLoadTask: Task<Void, Never>?
    @ObservationIgnored private var loadGeneration = 0
    @ObservationIgnored private var playbackLeaseID: UUID?
    /// 限定区间播放的结束秒数（`playRange` 写入，播到即自动暂停）；nil 表示不限
    @ObservationIgnored private var playRangeEnd: TimeInterval?

    var hasLoadedItem: Bool { currentURL != nil }

    init(player: AVPlayer = AVPlayer()) {
        self.player = player
    }

    /// 加载新音频文件：复用同一个 `AVPlayer`，先取消旧时长任务再替换 `AVPlayerItem`。
    func load(url: URL) {
        let standardized = url.standardizedFileURL
        ensureObserversInstalled()
        loadGeneration += 1
        let generation = loadGeneration
        durationLoadTask?.cancel()
        durationLoadTask = nil

        playRangeEnd = nil
        player.pause()
        isPlaying = false
        currentTime = 0
        duration = 0
        currentURL = standardized

        let item = AVPlayerItem(url: standardized)
        player.replaceCurrentItem(with: item)

        durationLoadTask = Task { @MainActor [weak self] in
            let dur = try? await item.asset.load(.duration)
            guard let self, !Task.isCancelled, self.loadGeneration == generation else { return }
            let seconds = dur.map(CMTimeGetSeconds) ?? 0
            self.duration = (seconds.isFinite && seconds > 0) ? seconds : 0
        }
    }

    /// 卸载当前音频条目并释放底层文件句柄，保留可复用的 `AVPlayer` 与观察者。
    func unload() {
        loadGeneration += 1
        durationLoadTask?.cancel()
        durationLoadTask = nil
        playRangeEnd = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
        currentURL = nil
        isPlaying = false
        currentTime = 0
        duration = 0
    }

    /// 显式清理资源，避免 deinit 中访问 @MainActor 隔离属性
    func invalidate() {
        unload()
        if let timeObserver = timeObserver {
            player.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        if let playbackLeaseID {
            MediaPlaybackCoordinator.unregister(playbackLeaseID)
            self.playbackLeaseID = nil
        }
    }

    private func ensureObserversInstalled() {
        if timeObserver == nil {
            let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
            timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
                // queue 为 .main；用 assumeOnMainThread 而非 assumeIsolated，
                // 避免 macOS 26 上无 Task 上下文时 executor 断言的崩溃隐患
                MainActor.assumeOnMainThread {
                    guard let self, self.currentURL != nil else { return }
                    let seconds = CMTimeGetSeconds(time)
                    self.currentTime = seconds.isFinite ? seconds : 0
                    self.isPlaying = self.player.timeControlStatus == .playing
                    self.pauseIfReachedPlayRangeEnd()
                }
            }
        }
        if playbackLeaseID == nil {
            playbackLeaseID = MediaPlaybackCoordinator.register { [weak self] mutatedURLs in
                guard let self, let playingURL = self.currentURL else { return }
                if MediaPlaybackCoordinator.matches(playingURL: playingURL, mutatedURLs: mutatedURLs) {
                    self.unload()
                }
            }
        }
    }

    func togglePlayPause() {
        guard hasLoadedItem else { return }
        if isPlaying { pause() } else { player.play() }
    }

    func pause() {
        playRangeEnd = nil
        player.pause()
        isPlaying = false
    }

    func seek(to seconds: TimeInterval) {
        guard hasLoadedItem else { return }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }

    /// 精确定位到指定秒并立即播放（点击转写时间行时调用）。
    /// 容差为零保证从片段起始处播放，本地音频的精确 seek 开销可忽略
    func seekAndPlay(to seconds: TimeInterval) {
        guard hasLoadedItem else { return }
        // 用户手动跳到别处，之前设定的试听区间不应再约束播放
        playRangeEnd = nil
        player.seek(
            to: CMTime(seconds: seconds, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
        player.play()
    }

    /// 限定区间播放（声纹标记页「试听某说话人最早一段」）：从 start 精确起播，
    /// 播到 end 自动暂停，避免一路播到会议结束。
    /// 边界检测挂在 0.5s 周期观察者上，最多多播 0.5s（用于辨人足够）
    func playRange(from start: TimeInterval, to end: TimeInterval) {
        guard hasLoadedItem else { return }
        playRangeEnd = end
        player.seek(
            to: CMTime(seconds: start, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
        player.play()
    }

    /// 试听区间播完即暂停（由周期观察者每次回调检查）
    private func pauseIfReachedPlayRangeEnd() {
        guard let end = playRangeEnd, currentTime >= end else { return }
        playRangeEnd = nil
        player.pause()
        isPlaying = false
    }
}

/// 录音详情视图
struct RecordingDetailView: View {
    @Environment(\.modelContext) private var modelContext
    let recording: AudioRecording
    @Bindable var viewModel: RecordingViewModel
    let settingsVM: SettingsViewModel
    let llmConfigs: [LLMConfig]
    var experience: AppExperience = .pro
    /// 转写控制（从侧边栏工具栏迁入，透传给 TranscriptView）
    var onTranscribe: (() -> Void)? = nil
    var onCancelTranscription: (() -> Void)? = nil
    /// 一键处理（转写 → 画面分析 → 总结 → 拆解待办），由宿主投递到处理队列
    var onOneClick: (() -> Void)? = nil
    var onCleanupAudio: (() -> Void)? = nil

    @State private var captureReport: RecordingCaptureReport?
    @State private var captureReportReadFailed = false
    @State private var captureReportExpanded = false
    @State private var selectedTab: DetailTab = .transcript
    @State private var selectedLLMConfig: LLMConfig?
    @State private var playerState = AudioPlayerState()
    /// 音频原件是否存在：`fileExists` 曾在 body 内每次求值都做同步 stat，
    /// 而播放进度每 0.5s 触发一次 body 重算；改为切换录音时算一次并缓存
    @State private var audioFileExistsCache = false
    /// 当前录音的声波包络；nil 表示分析中或无法读取音频，由完成标记区分
    @State private var waveform: AudioWaveform?
    @State private var waveformAnalysisFinished = false

    private struct PlaybackSource: Equatable {
        let fileURL: URL
        let audioRemovedAt: Date?
    }

    /// 临时模式（不落盘）：禁用全部编辑/分析入口，只保留浏览、播放、复制、导出
    private var isReadOnly: Bool { viewModel.persistence.capability.isTransient }

    /// 页签顺序即视频条目的处理链路：转写 → 画面（抽帧/判定/画面要点）→ 总结；
    /// 声明顺序与 availableTabs 保持一致
    enum DetailTab: String, CaseIterable {
        case transcript = "转写"
        case visual = "画面"
        case summary = "总结"

        /// 页签显示文案：`rawValue` 只作稳定标识，本地化走 LocalizedStringKey，
        /// 否则非中文界面下分段控件恒为中文
        var localizedTitle: LocalizedStringKey {
            switch self {
            case .transcript: return "转写"
            case .visual: return "画面"
            case .summary: return "总结"
            }
        }
    }

    /// 只有视频导入条目才展示画面页签。原始视频被「清理视频」删掉或在 Finder 里被移走时，
    /// 只要关键帧或画面要点还在就保留页签（产物才是这一页的内容）
    private var hasVideoAttachment: Bool {
        recording.videoFileName?.isEmpty == false || recording.hasVisualArtifacts
    }

    private var availableTabs: [DetailTab] {
        Self.availableTabs(experience: experience, hasVideoAttachment: hasVideoAttachment)
    }

    /// 页签可见性规则：画面页（抽帧 / 会议判定 / 画面要点）是专业模式能力，
    /// 普通模式**不展示该页签**，即使条目里留有历史画面产物（与 `allowsAnalysis`
    /// 的 `.videoUnderstanding` 判定同口径：普通模式本就不能发起画面对应动作）。
    /// 提取为静态方法以便回归测试，避免这条规则被后续改动悄悄放宽。
    nonisolated static func availableTabs(
        experience: AppExperience,
        hasVideoAttachment: Bool
    ) -> [DetailTab] {
        experience == .pro && hasVideoAttachment
            ? [.transcript, .visual, .summary]
            : [.transcript, .summary]
    }

    private var voiceprintHandler: (@MainActor (String, String) async throws -> Void)? {
        guard FeaturePolicy(experience: experience).allows(.voiceprintLibrary) else { return nil }
        return { speaker, name in
            try await viewModel.markVoiceprint(
                recording: recording,
                speaker: speaker,
                name: name,
                modelPath: settingsVM.diarizationModelPath,
                context: modelContext
            )
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            captureReportSection
            Divider()

            tabPicker

            Divider()

            // 共享模型选择条：仅消耗 LLM 的页签（总结/画面）显示，转写用 STT 配置不展示。
            // 此前总结/画面各自画了一份同状态选择条（观感上“两个下拉框”），
            // 现统一为详情页一份；系统菜单指示器与自绘 ⌄ 重叠的观感由 menuIndicator(.hidden) 消除
            if selectedTab != .transcript && FeaturePolicy(experience: experience).allows(.modelSelection) {
                LLMModelSelectorBar(
                    llmConfigs: llmConfigs,
                    selectedLLMConfig: $selectedLLMConfig,
                    showsVisionBadge: selectedTab == .visual
                )

                Divider()
            }

            tabContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task(id: PlaybackSource(fileURL: recording.fileURL, audioRemovedAt: recording.audioRemovedAt)) {
            prepareForRecordingSwitch()
            await loadWaveform()
        }
        .onChange(of: SourceNavigation.shared.request) { consumeSourceRequest() }
        .onChange(of: viewModel.captureReportRequestedFolder) { _, folder in
            if folder == recording.folderName { captureReportExpanded = true }
        }
        .onChange(of: experience) { _, _ in
            normalizeSelectedTab()
        }
        .onChange(of: selectedTab) { _, tab in
            handleTabChange(tab)
        }
        .onChange(of: settingsVM.activeLLMConfigID) {
            selectedLLMConfig = settingsVM.getActiveLLMConfig(from: llmConfigs)
        }
        .onChange(of: selectedLLMConfig) { _, config in
            // 详情页选中的模型写回全局「活动大模型配置」并持久化（与笔记详情页同一语义）：
            // 总结/画面/拆解待办与一键处理都按这里的配置执行，重开条目或重启应用后保持一致。
            // 旧实现只在切换条目时读一次全局配置，页内改选只影响当前会话。
            guard let config, config.id != settingsVM.activeLLMConfigID else { return }
            settingsVM.setActiveLLMConfig(config)
        }
        .onDisappear {
            // 视图离开时显式卸载当前条目并移除观察者，避免 AVPlayer 带着活跃 AVPlayerItem 析构
            playerState.invalidate()
        }
    }

    /// 关闭短暂横幅后仍可查看，内容随录音目录保存，不参与标题元数据重写。
    @ViewBuilder
    private var captureReportSection: some View {
        if let report = captureReport, !report.isEmpty {
            DisclosureGroup(isExpanded: $captureReportExpanded) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(report.interruptions) { interruption in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(interruption.message)
                                HStack(spacing: 4) {
                                    Text(interruption.observedStart, style: .time)
                                    if let end = interruption.observedEnd {
                                        Text(verbatim: "–")
                                        Text(end, style: .time)
                                    }
                                }
                                .foregroundStyle(.secondary)
                                if let last = interruption.lastSuccessfulWriteAt {
                                    HStack {
                                        Text("最近成功写入")
                                        Text(last, style: .time)
                                    }
                                    .foregroundStyle(.secondary)
                                }
                            }
                        }
                        ForEach(Array(report.issues.enumerated()), id: \.offset) { _, issue in
                            Text(issue.message)
                        }
                        if let last = report.microphoneLastSuccessfulWriteAt {
                            HStack {
                                Text("最近成功写入")
                                Text(last, style: .time)
                            }
                        }
                        if let skipped = report.skippedSegments, !skipped.isEmpty {
                            Text("已跳过的音频分片")
                            ForEach(skipped, id: \.self) { Text(verbatim: $0).textSelection(.enabled) }
                        }
                        if let repaired = report.repairedSegments, !repaired.isEmpty {
                            Text("音频分片已自动修复并合入录音。")
                        }
                        if report.retainedOriginals == true {
                            Text("应用已自动合并可用分片，原始音频分片同时保留。")
                        }
                        Text("以下时间是观察到的采集中断区间，不代表精确的声音缺失时长。")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
                }
                .frame(maxHeight: 180)
            } label: {
                Label("录音采集详情", systemImage: report.hasWarning ? "exclamationmark.triangle" : "info.circle")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        } else if captureReportReadFailed {
            Label("录音采集详情读取失败，请检查存储位置。", systemImage: "exclamationmark.triangle")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(8)
        }
    }

    // MARK: - 生命周期动作

    /// 切换录音：替换播放器、补默认模型、校正页签。
    /// 提到方法里是为了让 `body` 的修饰器链只保留一行调用——
    /// 这些闭包原先与 VStack 同属一个巨型表达式，是类型检查超时的一部分
    private func prepareForRecordingSwitch() {
        captureReport = nil
        captureReportReadFailed = false
        captureReportExpanded = viewModel.captureReportRequestedFolder == recording.folderName
        do { captureReport = try RecordingCaptureReportStore.load(in: recording.folderURL) }
        catch {
            captureReportReadFailed = true
            Logger(subsystem: "app.memozia", category: "CaptureReport")
                .error("读取采集详情失败：\(error.localizedDescription, privacy: .private)")
        }
        // 切换录音时复用同一个 AVPlayer，仅替换当前 AVPlayerItem，避免频繁创建/销毁播放器
        waveform = nil
        waveformAnalysisFinished = false
        let url = recording.fileURL
        let exists = FileManager.default.fileExists(atPath: url.path)
        audioFileExistsCache = exists
        if exists {
            playerState.load(url: url)
        } else {
            playerState.unload()
        }
        if selectedLLMConfig == nil {
            selectedLLMConfig = settingsVM.getActiveLLMConfig(from: llmConfigs)
        }
        normalizeSelectedTab()
        consumeSourceRequest()
    }

    private func consumeSourceRequest() {
        guard let request = SourceNavigation.shared.request, request.recordingID == recording.id else { return }
        selectedTab = .transcript
        // Preserve the request until this recording's player has been prepared.
        guard playerState.hasLoadedItem || !FileManager.default.fileExists(atPath: recording.fileURL.path) else { return }
        playerState.seekAndPlay(to: request.seconds)
        SourceNavigation.shared.request = nil
    }

    // MARK: - 声波图

    /// 加载当前录音的声波包络（播放条下方声波图）。
    ///
    /// 解码在后台执行，完成的结果经 `WaveformCache` 复用；切换条目时取消当前分析。
    /// 录音文件被清理或替换后 `fileExists` 为 false，直接跳过。
    private func loadWaveform() async {
        let url = recording.fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            waveform = nil
            waveformAnalysisFinished = true
            return
        }

        let result = await WaveformCache.shared.waveform(for: url)
        guard !Task.isCancelled else { return }
        waveform = result
        waveformAnalysisFinished = true
    }

    /// 页签可见性可能随专业模式变化：当前页签不再可用时回到「转写」
    private func normalizeSelectedTab() {
        if !availableTabs.contains(selectedTab) {
            selectedTab = .transcript
        }
    }

    /// 进入「画面」页签时暂停播放（抽帧与画面要点会占用 GPU/磁盘，且用户此时在看画面）
    private func handleTabChange(_ tab: DetailTab) {
        if tab == .visual {
            playerState.pause()
        }
    }

    // MARK: - 页签

    /// 分段控件单独成属性。`body` 曾把「分段控件 + 条件模型选择条 + 三路页签 switch」
    /// 挤在同一个表达式里，触发编译器
    /// `unable to type-check this expression in reasonable time`；拆成小表达式后逐块推断
    private var tabPicker: some View {
        Picker("录音", selection: $selectedTab) {
            ForEach(availableTabs, id: \.self) { tab in
                Text(tab.localizedTitle).tag(tab)
            }
        }
        .labelsHidden()
        .pickerStyle(.segmented)
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    /// 页签内容只做分支选择，各页视图各自独立推断（同因：避免三个大初始化器聚在一个表达式）
    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .transcript: transcriptTab
        case .summary: summaryTab
        case .visual: visualTab
        }
    }

    private var transcriptTab: some View {
        TranscriptView(
            recording: recording,
            // 转写与说话人区分合并为一根进度条：折算规则在 ViewModel（可离线单测）
            transcriptionProgress: viewModel.mergedTranscriptionProgress,
            processingStage: viewModel.mergedTranscriptionStage,
            canUndo: viewModel.canUndo,
            onSegmentEdit: { segment, newText in
                viewModel.updateSegmentText(segment, newText: newText, context: modelContext)
            },
            onUndo: {
                viewModel.undoLastEdit(context: modelContext)
            },
            onMarkdownEdit: { newMarkdown in
                viewModel.updateTranscriptMarkdown(recording, newMarkdown: newMarkdown, context: modelContext)
            },
            allowsEditing: FeaturePolicy(experience: experience).allows(.advancedTranscriptEditing) && !isReadOnly,
            onTranscribe: onTranscribe,
            onCancelTranscription: onCancelTranscription,
            onMarkVoiceprint: voiceprintHandler,
            transcriptVersion: viewModel.transcriptVersion,
            onSeek: { seconds in
                // 录音文件已删除时未加载条目，静默忽略点击
                playerState.seekAndPlay(to: seconds)
            },
            onPlayRange: { start, end in
                // 声纹标记弹窗的「试听」：从片段起点播放，播到片段结束自动暂停
                playerState.playRange(from: start, to: end)
            }
        )
    }

    private var summaryTab: some View {
        SummaryView(
            recording: recording,
            viewModel: viewModel,
            selectedLLMConfig: $selectedLLMConfig,
            defaultReminderListID: settingsVM.defaultReminderListID,
            isProMode: experience == .pro,
            isReadOnly: isReadOnly
        )
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme?.lowercased() == "memozia" else { return .systemAction }
            guard let seconds = SourceNavigation.seconds(from: url),
                  recording.segments.contains(where: { abs($0.startTime - seconds) < 0.01 }) else { return .discarded }
            selectedTab = .transcript
            playerState.seekAndPlay(to: seconds)
            return .handled
        })
    }

    private var visualTab: some View {
        VideoUnderstandingView(
            recording: recording,
            viewModel: viewModel,
            selectedLLMConfig: $selectedLLMConfig,
            allowsAnalysis: FeaturePolicy(experience: experience).allows(.videoUnderstanding),
            isReadOnly: isReadOnly
        )
    }

    // MARK: - 顶部播放器栏

    private var headerBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                EntryDetailTitle(item: .recording(recording), isReadOnly: isReadOnly) { title in
                    viewModel.updateRecordingTitle(recording, newTitle: title, context: modelContext)
                }
                .id(recording.id)
                Spacer(minLength: 0)
                transcriptionStatus
                #if os(macOS)
                if let videoURL = recording.videoFileURL,
                   FileManager.default.fileExists(atPath: videoURL.path) {
                    Button {
                        NSWorkspace.shared.open(videoURL)
                    } label: {
                        EntryActionIcon("打开原始视频", systemImage: "play.tv")
                    }
                    .buttonStyle(.borderless)
                    .help("打开原始视频")
                }
                #endif
                if experience == .pro, fileExists, !recording.folderName.isEmpty, let onCleanupAudio {
                    Button(role: .destructive, action: onCleanupAudio) {
                        EntryActionIcon("清理录音", systemImage: "trash.slash")
                    }
                    .buttonStyle(.borderless)
                    .help("清理录音")
                    .disabled(isReadOnly || MediaCleanupService.shared.isRunning)
                }
            }

            if fileExists, playerState.hasLoadedItem {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) {
                        PlaybackControls(state: playerState)
                        oneClickButton.fixedSize()
                    }
                    VStack(alignment: .trailing, spacing: 6) {
                        PlaybackControls(state: playerState)
                        oneClickButton
                    }
                }
                WaveformStrip(state: playerState, waveform: waveform, isLoading: !waveformAnalysisFinished)
            } else if !fileExists {
                Label("录音文件已删除", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(EntryColor.metadata)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var oneClickButton: some View {
        if let onOneClick {
            Button("一键处理", systemImage: "wand.and.stars", action: onOneClick)
                .buttonStyle(.borderedProminent)
                .help(experience == .pro ? "一键处理：转写 → 画面分析 → 总结 → 拆解待办" : "转写、总结、待办一次跑完")
                .disabled(isReadOnly)
        }
    }

    private var fileExists: Bool { audioFileExistsCache }

    private var transcriptionStatus: some View {
        let status = recording.transcriptionStatus
        let title: LocalizedStringKey
        let symbol: String
        switch status {
        case .pending:    (title, symbol) = ("等待转写", "clock")
        case .processing: (title, symbol) = ("转写中", "waveform")
        case .completed:  (title, symbol) = ("已转写", "checkmark.circle")
        case .failed:     (title, symbol) = ("转写失败", "exclamationmark.triangle.fill")
        }
        return ViewThatFits(in: .horizontal) {
            Label(title, systemImage: symbol).fixedSize()
            Label(title, systemImage: symbol).labelStyle(.iconOnly)
        }
        .help(title)
        .font(.callout)
        .foregroundStyle(EntryColor.metadata)
    }
}

/// 录音和笔记使用相同的标题编辑方式。按条目 ID 重建，切换时不沿用另一条的草稿。
struct EntryDetailTitle: View {
    let item: ListItem
    let isReadOnly: Bool
    let onRename: (String) -> Void
    @State private var isEditing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            EntryIcon(item: item)
            if isEditing && !isReadOnly {
                TextField("标题", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .onAppear { focused = true }
                    .onSubmit {
                        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !name.isEmpty && name != item.title { onRename(name) }
                        isEditing = false
                    }
                    .onExitCommand { isEditing = false }
            } else if isReadOnly {
                title
            } else {
                Button {
                    draft = item.title
                    isEditing = true
                } label: {
                    HStack(spacing: 6) {
                        title
                        Image(systemName: "pencil")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("重命名")
                .accessibilityHint("重命名")
                .accessibilityIdentifier("entry.rename")
            }
        }
        .font(.title2.weight(.semibold))
        .frame(minHeight: 28)
    }

    private var title: some View {
        Text(item.title)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .truncationMode(.middle)
            .help(item.title)
    }
}

/// 命中区放在 Button 的 label 内，图形缩小时仍能用鼠标和键盘操作。
struct EntryActionIcon: View {
    let title: LocalizedStringKey
    let systemImage: String

    init(_ title: LocalizedStringKey, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        Label(title, systemImage: systemImage)
            .labelStyle(.iconOnly)
            .frame(minWidth: 28, minHeight: 28)
            .contentShape(Rectangle())
    }
}

// MARK: - 共享 LLM 模型选择条（详情页总结/画面页签顶部一份）

/// 使用带可见标签和系统展开指示器的原生 Picker。
struct LLMModelSelectorBar: View {
    let llmConfigs: [LLMConfig]
    @Binding var selectedLLMConfig: LLMConfig?
    /// 「画面」页签附加能力徽标：视觉模型直发帧图，非视觉模型降级本地 OCR
    var showsVisionBadge: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            Picker("模型", selection: $selectedLLMConfig) {
                Text("内置 Qwen3.5-2B").tag(LLMConfig.builtInQwen as LLMConfig?)
                Divider()
                ForEach(llmConfigs) { config in
                    Text(config.name).tag(config as LLMConfig?)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: 280)
            .layoutPriority(1)
            Spacer(minLength: 0)

            if let config = selectedLLMConfig {
                ViewThatFits(in: .horizontal) {
                    modelCapabilities(config).fixedSize()
                    modelCapabilities(config).labelStyle(.iconOnly)
                }
                .font(.callout)
                .foregroundStyle(EntryColor.metadata)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    private func modelCapabilities(_ config: LLMConfig) -> some View {
        HStack(spacing: 10) {
            if showsVisionBadge {
                Label(config.supportsVision ? "图片理解" : "本地 OCR",
                      systemImage: config.supportsVision ? "eye" : "text.viewfinder")
                    .help(config.supportsVision ? "图片理解" : "本地 OCR")
            }
            Label(config.isLocal ? "本地" : "云端", systemImage: config.isLocal ? "house" : "cloud")
                .help(config.isLocal ? "本地" : "云端")
        }
    }
}

// MARK: - 播放进度子视图（隔离 0.5s 的高频刷新）

/// 只有播放控件和声波图订阅每 0.5 秒变化的时间，正文和标题不跟着重建。
private struct PlaybackControls: View {
    let state: AudioPlayerState

    var body: some View {
        HStack(spacing: 8) {
            Button { state.togglePlayPause() } label: {
                Label(state.isPlaying ? "暂停" : "播放",
                      systemImage: state.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(.largeTitle)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.tint)
            .help(state.isPlaying ? "暂停" : "播放")
            .accessibilityIdentifier("playback.toggle")

            Text(state.currentTime.formattedAsDuration(forceHours: state.duration >= 3600))
                .fixedSize()
            if state.duration.isFinite, state.duration > 0 {
                Slider(value: Binding(get: { state.currentTime }, set: { state.seek(to: $0) }),
                       in: 0...state.duration)
                    .frame(minWidth: 64)
                    .accessibilityLabel("播放进度")
                    .accessibilityValue(state.currentTime.formattedAsDuration())
                Text(state.duration.formattedAsDuration())
                    .foregroundStyle(EntryColor.metadata)
                    .fixedSize()
            } else {
                Spacer(minLength: 0)
            }
        }
        .font(.callout.monospacedDigit())
    }
}
