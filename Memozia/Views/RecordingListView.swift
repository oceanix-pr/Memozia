import SwiftUI
import SwiftData

/// 录音列表视图（侧边栏）- 合并显示录音与快捷笔记
struct RecordingListView: View {
    let recordings: [AudioRecording]
    let quickNotes: [QuickNote]
    /// 多选绑定（Set）：macOS List 自动支持 ⌘点击/⇧点击范围选择
    @Binding var selectedListItems: Set<ListItem>
    var onScreenshot: () -> Void = {}
    let onDeleteRecording: (AudioRecording) -> Void
    var onDeleteQuickNote: (QuickNote) -> Void = { _ in }
    let onRecordingTitleChange: (AudioRecording, String) -> Void
    var onQuickNoteTitleChange: (QuickNote, String) -> Void = { _, _ in }
    /// 捕获（截图/录屏统一会话）属专业能力，仅专业模式显示。
    var experience: AppExperience = .pro
    var showHiddenRecordings: Bool = false
    var allowsMultipleSelection: Bool = true
    /// P1-5: 编辑标题的条目 ID（替代 NotificationCenter 广播）
    @Binding var editingItemID: String?
    var isMeetingRecording: Bool = false
    var isMeetingRecordingStarting: Bool = false
    var isWaitingForRecordingPermission = false
    /// 菜单直接挂在持有 selection 的 List 上，避免外层容器截断列表的选择上下文。
    var contextMenuContent: (Set<ListItem>) -> AnyView = { _ in AnyView(EmptyView()) }
    var onToggleMeetingRecording: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var searchIndex = FullTextSearch.Index()
    @State private var searchText = ""
    /// P2-7: 防抖后的搜索文本
    @State private var debouncedSearchText = ""
    @State private var searchRequest = UUID()
    @State private var searchHits: [String: FullTextSearch.Hit] = [:]
    @State private var searchUnreadable = 0
    @State private var isSearching = false
    /// 自定义搜索框焦点（⌘F 聚焦、Esc 清空/失焦）
    @FocusState private var searchFieldFocused: Bool
    /// 过滤+排序+按月分组结果缓存：仅在输入（搜索/隐藏开关/数据源）变化时重算，
    /// 避免选中切换等无关 body 重算反复执行 O(n log n) 排序
    @State private var filteredGroups: [MonthGroup] = []
    /// 当前处于折叠状态的月份分组 key（yyyy-MM）。默认仅当月（及选中条目所在月份）
    /// 展开，其余月份折叠：首屏只构建当月行视图，提升启动加载性能
    @State private var collapsedMonths: Set<String> = []
    /// 用户手动切换过折叠状态的月份：这些月份的展开/折叠完全由用户操作决定，
    /// 不再被 recompute 的默认规则（当月展开/其余折叠）重置
    @State private var userToggledMonths: Set<String> = []

    /// 待办数量索引：条目文件夹名 → 待办统计（仅收录条数 > 0 的条目）。
    /// 待办存于条目文件夹的加密 todos.json（非 SwiftData），文件为权威源。
    /// 对账按 todos.json 的 mtime 增量进行：未变化的目录直接复用缓存，
    /// 只重新读取发生变化的目录（旧实现每次数据源变化/待办通知都全库解密解析一遍）
    @State private var todoIndex: [String: EntryTodoCount] = [:]
    /// 待办索引重建请求：全量对账，或仅重算某个条目（通知携带文件夹名时）。
    /// 更换 token 即重算，`.task(id:)` 自动取消上一轮以避免并发扫描。
    private enum TodoScanRequest: Equatable {
        case all(UUID)
        case folder(String, UUID)
    }
    @State private var todoScanRequest = TodoScanRequest.all(UUID())

    /// 月份分组（key 为 yyyy-MM，倒序排列）
    private struct MonthGroup: Identifiable {
        let key: String
        /// 分组标题锚点日期（用于本地化月份显示）
        let titleDate: Date
        let items: [ListItem]

        var id: String { key }
    }

    /// 原生列表的结构身份。只有条目增删、重排或过滤改变时重建；
    /// 标题、处理状态和待办数量更新不重建，避免打断编辑。
    private var listContentIdentity: [[String]] {
        filteredGroups.map { [$0.key] + $0.items.map(\.id) }
    }

    /// 月份分组 key 格式化器（yyyy-MM，字符串倒序即时间倒序）
    /// 用 autoupdatingCurrent 而非 current：本实例长期存活，捕获 current 会把时区快照冻住，
    /// 用户改系统时区后分组口径会与新条目命名口径不一致
    private static let monthKeyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.autoupdatingCurrent
        return formatter
    }()

    /// P1-3: 单次遍历合并+过滤+排序，再按月分组缓存
    private func recomputeFilteredItems() {
        let search = debouncedSearchText
        var items: [ListItem] = []

        for recording in recordings {
            if !showHiddenRecordings && recording.isHidden { continue }
            if !search.isEmpty && searchHits[recording.folderName] == nil { continue }
            items.append(.recording(recording))
        }

        for note in quickNotes {
            if !showHiddenRecordings && note.isHidden { continue }
            if !search.isEmpty && searchHits[note.folderName] == nil { continue }
            items.append(.quickNote(note))
        }

        items.sort { $0.createdAt > $1.createdAt }

        // 按月分组：items 已按时间倒序，组内顺序直接保持；key 字典序倒序即月份倒序
        var byMonth: [String: [ListItem]] = [:]
        for item in items {
            byMonth[Self.monthKeyFormatter.string(from: item.createdAt), default: []].append(item)
        }
        filteredGroups = byMonth
            .sorted { $0.key > $1.key }
            .map { MonthGroup(key: $0.key, titleDate: $0.value[0].createdAt, items: $0.value) }

        applyDefaultCollapseStates()
    }

    private func searchContents() async {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            // 无搜索时，列表由 onAppear 和数据变更监听负责更新。
            guard isSearching || !debouncedSearchText.isEmpty else { return }
            searchHits = [:]
            searchUnreadable = 0
            debouncedSearchText = ""
            isSearching = false
            recomputeFilteredItems()
            return
        }
        do { try await Task.sleep(for: .milliseconds(300)) } catch { return }
        isSearching = true
        do {
            let result = try await searchIndex.search(query, in: modelContext.container, includeHidden: showHiddenRecordings)
            try Task.checkCancellation()
            searchHits = result.hits
            searchUnreadable = result.unreadable
            debouncedSearchText = query
            isSearching = false
            recomputeFilteredItems()
        } catch is CancellationError { return }
        catch {
            guard !Task.isCancelled else { return }
            searchHits = [:]
            debouncedSearchText = query
            searchUnreadable = 1
            isSearching = false
            recomputeFilteredItems()
        }
    }

    /// 增量重建待办索引：主线程只快照条目文件夹名（@Model 不跨 actor 传递），
    /// 后台按 mtime 对账——仅 mtime 变化的目录才读取/解密/解析 todos.json，
    /// 未变化的目录复用上一轮缓存。避免每次数据源变化或待办通知都全库读盘。
    /// 收到带文件夹名的通知时只重算该条目（`reconcileOne`）。
    private func rebuildTodoIndex(for request: TodoScanRequest) async {
        // 只快照文件夹名：URL 解析（`folderURL` 内含月度目录探测的同步 stat）放到后台，
        // 避免主线程为每条目做一次 stat
        let folders: [String]
        switch request {
        case .all:
            folders = recordings.map { $0.folderName } + quickNotes.map { $0.folderName }
        case .folder:
            folders = []
        }
        let previous = todoIndex

        let worker = Task.detached(priority: .utility) { () -> [String: EntryTodoCount] in
            switch request {
            case .all:
                return TodoCountIndex.reconcile(previous: previous, folders: folders)
            case .folder(let folderName, _):
                // 单条目：只对该目录 stat（必要时读一次），其它条目复用缓存
                return TodoCountIndex.reconcileOne(previous: previous, folderName: folderName)
            }
        }
        // task(id:) 被新一轮扫描替换时，把取消显式传给 detached worker；否则旧扫描会继续
        // 全库读盘并与新扫描重叠。
        let index = await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }

        guard !Task.isCancelled else { return }
        todoIndex = index
    }

    /// 应用默认折叠规则：当月及选中条目所在月份展开，其余月份折叠。
    /// 用户手动切换过（userToggledMonths）的月份保持用户状态；
    /// 折叠状态下不构建组内行视图（见 monthGroupRow），首屏仅加载当月条目
    private func applyDefaultCollapseStates() {
        let currentMonthKey = Self.monthKeyFormatter.string(from: Date())
        // 选中条目所在月份保持展开：导入旧录音等程序化选中不应落在被折叠的分组里
        let selectedMonthKeys = Set(
            selectedListItems.map { Self.monthKeyFormatter.string(from: $0.createdAt) }
        )
        for group in filteredGroups {
            guard !userToggledMonths.contains(group.key) else { continue }
            if group.key == currentMonthKey || selectedMonthKeys.contains(group.key) {
                collapsedMonths.remove(group.key)
            } else {
                collapsedMonths.insert(group.key)
            }
        }
    }

    /// 分组是否展开：搜索中强制展开全部分组（否则匹配结果可能被折叠隐藏），
    /// 搜索清空后各分组恢复用户操作/默认规则的折叠状态
    private func isMonthExpanded(_ key: String) -> Bool {
        !debouncedSearchText.isEmpty || !collapsedMonths.contains(key)
    }

    /// 月份分组的展开绑定（折叠状态存于 collapsedMonths，默认仅当月展开）
    private func expandedBinding(for key: String) -> Binding<Bool> {
        Binding(
            get: { isMonthExpanded(key) },
            set: { expanded in
                // 手动切换过的月份不再跟随默认规则，保持用户意图
                userToggledMonths.insert(key)
                if expanded {
                    collapsedMonths.remove(key)
                } else {
                    collapsedMonths.insert(key)
                }
            }
        )
    }

    /// 是否有可见条目（用于空状态判断，不创建中间数组）
    private var hasVisibleItems: Bool {
        if !showHiddenRecordings {
            return recordings.contains { !$0.isHidden }
                || quickNotes.contains { !$0.isHidden }
        }
        return !recordings.isEmpty || !quickNotes.isEmpty
    }

    /// 普通模式仍复用 Set 选中结构，但把 ⌘/⇧ 点击收敛为最后一个新选项。
    private var effectiveSelection: Binding<Set<ListItem>> {
        Binding(
            get: { selectedListItems },
            set: { newSelection in
                guard !allowsMultipleSelection, newSelection.count > 1 else {
                    selectedListItems = newSelection
                    return
                }
                let newlySelected = newSelection.subtracting(selectedListItems).first
                if let item = newlySelected ?? newSelection.first {
                    selectedListItems = [item]
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            searchField
            if searchUnreadable > 0 && !searchText.isEmpty {
                Label("部分内容无法读取，搜索结果可能不完整。", systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }

            // 合并列表（按月分组，分组可折叠）
            // List 内容提取为 listContent、分组行提取为 monthGroupRow：
            // body 内闭包嵌套过深会导致类型检查超时
            List(selection: effectiveSelection) {
                listContent
            }
            // macOS List 在 DisclosureGroup 内增删行时可能保留旧行画面，
            // 仅重建月份分组仍会叠影，需要按有序成员身份重建原生列表。
            // 搜索、选择及月份折叠状态均由 List 外持有。
            .id(listContentIdentity)
            .listStyle(.sidebar)
            .accessibilityLabel("录音与笔记")
            .contextMenu(forSelectionType: ListItem.self) { items in
                contextMenuContent(items)
            }
        }
        .navigationTitle(AppBranding.displayName)
        // P2-7: 搜索防抖，300ms 内连续输入只触发一次过滤
        .task(id: searchRequest) { await searchContents() }
        .onChange(of: searchText) { searchRequest = UUID() }
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave).receive(on: DispatchQueue.main)) { _ in
            if !searchText.isEmpty { searchRequest = UUID() }
        }
        // 输入变化才重算列表；@Query 刷新带来的数组身份变化同样触发。
        // 注意：@Model 按身份判等，隐藏/取消隐藏等原地修改 isHidden 的操作不会改变
        // recordings/quickNotes 数组的判等结果，必须额外监听 isHidden 集合变化才能触发重算
        .onAppear { recomputeFilteredItems() }
        .onChange(of: showHiddenRecordings) { recomputeFilteredItems(); searchRequest = UUID() }
        .onChange(of: recordings) {
            recomputeFilteredItems()
            todoScanRequest = .all(UUID())
            searchRequest = UUID()
        }
        .onChange(of: quickNotes) {
            recomputeFilteredItems()
            todoScanRequest = .all(UUID())
            searchRequest = UUID()
        }
        .onChange(of: recordings.map(\.isHidden)) { recomputeFilteredItems(); searchRequest = UUID() }
        .onChange(of: quickNotes.map(\.isHidden)) { recomputeFilteredItems(); searchRequest = UUID() }
        // 待办索引：启动与数据源变化时重建（后台增量对账，不阻塞列表）
        .task(id: todoScanRequest) { await rebuildTodoIndex(for: todoScanRequest) }
        // 待办写入/删除/清除后重建（todos.json 变更通知；发布方可能在后台线程）。
        // 通知带 folderName 时只重算该条目（省掉全库 stat）；不带则退回全量对账
        .onReceive(
            NotificationCenter.default.publisher(for: .todoDocumentDidChange)
                .receive(on: DispatchQueue.main)
        ) { note in
            let changedFolder = note.userInfo?[TodoDocument.folderNameUserInfoKey] as? String
            Task {
                await searchIndex.invalidateTodo(folder: changedFolder)
                if !searchText.isEmpty { searchRequest = UUID() }
            }
            if let folder = changedFolder,
               !folder.isEmpty {
                todoScanRequest = .folder(folder, UUID())
            } else {
                todoScanRequest = .all(UUID())
            }
        }
        #if os(macOS)
        .frame(minWidth: 240)
        #endif
        .toolbar {
            sidebarToolbarItems
        }
    }

    // MARK: - 搜索框

    /// 搜索只过滤侧栏。保持 ⌘F 聚焦、Esc 先清空再退出，进度和错误就近显示。
    private var searchField: some View {
        searchFieldSurface
            .overlay {
                if searchFieldFocused || contrast == .increased {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(searchFieldFocused ? Color.accentColor : .primary,
                                      lineWidth: searchFieldFocused ? 2 : 1)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            #if os(macOS)
            .onExitCommand {
                if searchText.isEmpty {
                    searchFieldFocused = false
                } else {
                    clearSearch()
                }
            }
            #endif
            .background {
                Button("查找") { searchFieldFocused = true }
                    .keyboardShortcut("f", modifiers: .command)
                    .frame(width: 0, height: 0)
                    .opacity(0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }

    @ViewBuilder
    private var searchFieldSurface: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let content = HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("", text: $searchText)
                .accessibilityLabel("搜索标题、原文、总结或待办")
                .accessibilityIdentifier("library.fullTextSearch")
                .help("搜索标题、原文、总结或待办")
                .textFieldStyle(.plain)
                .background(alignment: .leading) {
                    // 长译文和窄侧栏使用简短提示，完整搜索范围保留在悬停和朗读说明中。
                    if searchText.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            Text("搜索标题、原文、总结或待办").fixedSize()
                            Text("查找")
                        }
                        .foregroundStyle(EntryColor.metadata)
                        .padding(.leading, 2)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .focused($searchFieldFocused)
                .onSubmit { searchFieldFocused = false }
            if isSearching {
                ProgressView().controlSize(.small).accessibilityLabel("处理中")
            }
            if !searchText.isEmpty {
                Button(action: clearSearch) {
                    Label("清除搜索", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("清除搜索")
                .accessibilityIdentifier("library.clearSearch")
            }
        }
        .font(.body)
        .padding(.leading, 10)
        .padding(.trailing, searchText.isEmpty ? 10 : 3)
        .frame(minHeight: 34)

        if #available(macOS 26.0, *), !reduceTransparency, contrast != .increased {
            content.glassEffect(.regular.interactive(), in: shape)
        } else {
            content.background(.background, in: shape)
        }
    }

    private func clearSearch() {
        searchText = ""
        searchFieldFocused = true
    }

    /// List 内容：空状态或月份分组列表
    @ViewBuilder
    private var listContent: some View {
        if filteredGroups.isEmpty {
            if !hasVisibleItems {
                // 主要操作由详情区承载，侧栏避免重复一套空状态和操作指引。
                Label("暂无条目", systemImage: "tray")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
                    .listRowSeparator(.hidden)
            } else if !isSearching && !debouncedSearchText.isEmpty {
                ContentUnavailableView.search(text: debouncedSearchText)
                    .listRowSeparator(.hidden)
            }
        } else {
            // 月份分组不可手动添加：仅由条目数据驱动，新增条目自动带出对应月份分组
            ForEach(filteredGroups) { group in
                monthGroupRow(group)
            }
        }
    }

    /// 单个月份分组（可折叠）：折叠状态下不构建组内行视图，展开时才加载
    private func monthGroupRow(_ group: MonthGroup) -> some View {
        DisclosureGroup(isExpanded: expandedBinding(for: group.key)) {
            if isMonthExpanded(group.key) {
                ForEach(group.items) { item in
                    deletableRenamableRow(item)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(group.titleDate, format: .dateTime.year().month(.wide))
                    .fontWeight(.semibold)
                Spacer()
                Text(group.items.count, format: .number)
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 列表项行视图

    /// 列表行（选中态 + tag + 双向滑动操作）。
    /// 单独提取为方法：避免 body 内 ForEach → 条件 → 修饰符链嵌套过深导致类型检查超时
    private func deletableRenamableRow(_ item: ListItem) -> some View {
        LibraryEntryRow(
            item: item,
            isSelected: selectedListItems.contains(item),
            editingItemID: $editingItemID,
            todoCount: todoIndex[item.folderName]?.totalCount ?? 0,
            hit: debouncedSearchText.isEmpty ? nil : searchHits[item.folderName],
            onRename: { newTitle in
                switch item {
                case .recording(let recording): onRecordingTitleChange(recording, newTitle)
                case .quickNote(let note): onQuickNoteTitleChange(note, newTitle)
                }
            },
            onLocate: { request in
                selectedListItems = [item]
                SourceNavigation.shared.request = request
            }
        )
            .tag(item)
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(role: .destructive) {
                    deleteItem(item)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
            .swipeActions(edge: .leading) {
                Button {
                    editingItemID = item.id
                } label: {
                    Label("重命名", systemImage: "pencil")
                }
                .tint(.blue)
            }
    }

    // MARK: - 删除

    private func deleteItem(_ item: ListItem) {
        switch item {
        case .recording(let recording):
            onDeleteRecording(recording)
        case .quickNote(let note):
            onDeleteQuickNote(note)
        }
    }

    // MARK: - 侧边栏工具栏项

    private var recordingStartTitle: LocalizedStringKey {
        isWaitingForRecordingPermission ? "正在准备系统录音…" : "正在启动录音…"
    }

    @ToolbarContentBuilder
    private var sidebarToolbarItems: some ToolbarContent {
        #if os(macOS)
        // 会议录音按钮
        ToolbarItem(placement: .primaryAction) {
            Button {
                onToggleMeetingRecording()
            } label: {
                if isMeetingRecordingStarting {
                    Label(recordingStartTitle, systemImage: "hourglass")
                } else {
                    Label(isMeetingRecording ? "停止" : "录音",
                          systemImage: isMeetingRecording ? "stop.circle.fill" : "record.circle")
                }
            }
            .controlSize(.large)
            .disabled(isMeetingRecordingStarting)
            .tint(isMeetingRecording ? .red : nil)
            .help(isMeetingRecordingStarting ? recordingStartTitle : (isMeetingRecording ? "停止录音" : "开始会议录音"))
        }

        // 统一「捕获」纯按钮（下拉菜单已取消，目标选择与静/动出口全部收敛到截图悬浮工具栏）：
        // 点按进默认模式会话 → 拖拽=区域 / 悬停单击=窗口 / 空格=全屏，
        // 选定后悬浮工具栏一个地方分流出口：保存/复制/钉住/OCR/文件 或「录制」录为视频；
        // 录屏一步直达（录全屏）与声源/质量快切保留在菜单栏「捕获屏幕」。
        // 仅专业模式显示：普通模式仍可用 ⌃⌘S 与菜单栏「区域截图」完成基础区域截图，
        // 但不暴露这扇通往窗口/全屏/录屏的专业入口。
        if experience == .pro {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    onScreenshot()
                } label: {
                    Label("捕获", systemImage: "camera.viewfinder")
                }
                .controlSize(.large)
                .help("捕获屏幕：拖拽选区域、单击选窗口、空格全屏；悬浮工具栏可保存截图或录制为视频（全局热键 ⌃⌘S）")
            }
        }
        #endif
    }
}

// MARK: - 待办数量索引

/// 单个条目的待办统计（Sendable，可跨后台任务传递）。
///
/// 列表「已拆待办」状态派生自本结构：条目文件夹名（entryID）→ 统计。
/// `sourceModificationDate` 记录 todos.json 的修改时间，下一次对账时据此跳过
/// 未变化的目录（旧实现每次都把全库 todos.json 解密 + 解析一遍）。
struct EntryTodoCount: Sendable, Equatable {
    /// 条目文件夹名（与 `ListItem.folderName` 同源）
    let entryID: String
    /// 未完成待办数（尚未写入提醒事项）
    let openCount: Int
    /// 已完成待办数（已写入提醒事项）
    let completedCount: Int
    /// todos.json 的修改时间；nil 表示读取不到 mtime
    let sourceModificationDate: Date?

    /// 待办总数（列表徽标判据：> 0 即显示「已拆待办」）
    var totalCount: Int { openCount + completedCount }
}

/// 待办数量索引的纯函数集合：把对账决策从文件系统 I/O 中解耦，便于离线单测。
/// 全部为 nonisolated 静态方法，可在后台任务中调用。
enum TodoCountIndex {

    /// 由待办文档构建统计；空文档返回 nil（等同未拆待办，不入索引）
    static func make(entryID: String, items: [TodoItem], modificationDate: Date?) -> EntryTodoCount? {
        guard !items.isEmpty else { return nil }
        let completed = items.filter { $0.status == .exported }.count
        return EntryTodoCount(
            entryID: entryID,
            openCount: items.count - completed,
            completedCount: completed,
            sourceModificationDate: modificationDate
        )
    }

    /// 是否需要重新读取该目录的待办文件（按 mtime 判定）：
    /// - 两侧都没有修改时间（无文件且无缓存）：无需处理
    /// - 只有一侧有：文件新增或被删除，需要重算
    /// - 两侧都有：mtime 变化才需要
    static func needsRefresh(cached: EntryTodoCount, modificationDate: Date?) -> Bool {
        switch (cached.sourceModificationDate, modificationDate) {
        case (nil, nil):                    return false
        case let (cachedDate?, fileDate?):  return cachedDate != fileDate
        default:                            return true
        }
    }

    /// 增量对账：复用未变化目录的缓存，仅重新读取 mtime 变化的目录，
    /// 并剔除已不在列表中的条目。全程不触碰 SwiftData / MainActor。
    static func reconcile(
        previous: [String: EntryTodoCount],
        folders: [String]
    ) -> [String: EntryTodoCount] {
        var result: [String: EntryTodoCount] = [:]
        result.reserveCapacity(previous.count)
        var seen = Set<String>()
        seen.reserveCapacity(folders.count)
        for folderName in folders where !folderName.isEmpty {
            // 去重：同一文件夹名可能同时出现在录音与笔记数据源里
            guard seen.insert(folderName).inserted else { continue }
            if Task.isCancelled { break }
            let folderURL = AudioRecording.resolveFolderURL(forFolderName: folderName)
            let fileURL = folderURL.appendingPathComponent(TodoDocument.fileName)
            let modificationDate = (try? fileURL.resourceValues(
                forKeys: [.contentModificationDateKey]
            ))?.contentModificationDate
            if let cached = previous[folderName],
               !needsRefresh(cached: cached, modificationDate: modificationDate) {
                result[folderName] = cached
                continue
            }
            guard let document = TodoDocument.load(from: folderURL),
                  let entry = make(
                    entryID: folderName,
                    items: document.items,
                    modificationDate: modificationDate
                  ) else {
                continue
            }
            result[folderName] = entry
        }
        return result
    }

    /// 只重算单个条目的统计（待办变更通知带 folderName 时用）：
    /// 复用其余条目的缓存，只对该目录做一次 `stat`（必要时再读一次 `todos.json`），
    /// 省掉全库逐个 `stat`。该目录的 `todos.json` 已不存在时删除其索引项。
    static func reconcileOne(
        previous: [String: EntryTodoCount],
        folderName: String
    ) -> [String: EntryTodoCount] {
        guard !folderName.isEmpty else { return previous }
        var result = previous
        let folderURL = AudioRecording.resolveFolderURL(forFolderName: folderName)
        let fileURL = folderURL.appendingPathComponent(TodoDocument.fileName)
        let modificationDate = (try? fileURL.resourceValues(
            forKeys: [.contentModificationDateKey]
        ))?.contentModificationDate
        if let document = TodoDocument.load(from: folderURL),
           let entry = make(
            entryID: folderName,
            items: document.items,
            modificationDate: modificationDate
           ) {
            result[folderName] = entry
        } else {
            result.removeValue(forKey: folderName)
        }
        return result
    }
}

// MARK: - 条目外观

/// 侧栏和详情共用的颜色。选中或增强对比度时用系统前景色，保留符号区分类型。
struct EntryColor: ShapeStyle {
    let light: UInt32
    let dark: UInt32

    static let audio = Self(light: 0xAE381C, dark: 0xFF9575)
    static let video = Self(light: 0x155B9B, dark: 0x81C0FF)
    static let image = Self(light: 0x854E08, dark: 0xFFC56C)
    static let text = Self(light: 0x6848A5, dark: 0xC6A4FF)
    static let metadata = Self(light: 0x535961, dark: 0xC0C6CE)

    func resolve(in environment: EnvironmentValues) -> Color {
        guard environment.colorSchemeContrast != .increased else { return .primary }
        let rgb = environment.colorScheme == .dark ? dark : light
        return Color(.sRGB, red: Double(rgb >> 16) / 255,
                     green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct EntryIcon: View {
    let item: ListItem
    var isSelected = false

    private var style: (symbol: String, color: EntryColor) {
        switch item {
        case .recording(let recording):
            let kind = recording.mediaKind
            return (kind.iconName, kind == .audio ? .audio : .video)
        case .quickNote(let note):
            return note.isImageNote ? ("photo.fill", .image) : ("text.bubble.fill", .text)
        }
    }

    var body: some View {
        let style = style
        Image(systemName: style.symbol)
            .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(style.color))
            .accessibilityHidden(true)
    }
}

/// 一行保留一个处理状态。待办计数是已提取的总条数，不代表已完成或已写入提醒事项。
enum LibraryRowStatus: Equatable {
    case pending, processing, failed, summarized, todos(Int)

    static func resolve(transcription: TranscriptionStatus?, hasSummary: Bool, todoCount: Int) -> Self? {
        switch transcription {
        case .pending: return .pending
        case .processing: return .processing
        case .failed: return .failed
        case .completed, nil:
            if todoCount > 0 { return .todos(todoCount) }
            return hasSummary ? .summarized : nil
        }
    }

    var title: String {
        switch self {
        case .pending: String(localized: "未转写")
        case .processing: String(localized: "转写中")
        case .failed: String(localized: "转写失败")
        case .summarized: String(localized: "已总结")
        case .todos(let count): String(localized: "已拆待办") + " " + count.formatted()
        }
    }

    var symbol: String {
        switch self {
        case .pending: "clock"
        case .processing: "waveform"
        case .failed: "exclamationmark.triangle.fill"
        case .summarized: "doc.text"
        case .todos: "checklist"
        }
    }
}

private struct LibraryEntryRow: View {
    let item: ListItem
    let isSelected: Bool
    @Binding var editingItemID: String?
    let todoCount: Int
    let hit: FullTextSearch.Hit?
    let onRename: (String) -> Void
    let onLocate: (SourceNavigation.Request) -> Void
    @State private var draft = ""
    @FocusState private var editing: Bool

    private var metadataStyle: AnyShapeStyle {
        isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(EntryColor.metadata)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            EntryIcon(item: item, isSelected: isSelected)
                .font(.title3)
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 4) {
                if editingItemID == item.id {
                    titleEditor
                } else {
                    switch item {
                    case .recording(let recording):
                        let status = LibraryRowStatus.resolve(
                            transcription: recording.transcriptionStatus,
                            hasSummary: recording.transcriptionStatus == .completed && todoCount == 0
                                && !recording.decryptedSummary.isEmpty, todoCount: todoCount
                        )
                        let type = recording.mediaKind == .audio ? String(localized: "录音") : String(localized: "录屏")
                        let label = String(format: String(localized: "%@ %@，时长 %@，状态 %@，创建于 %@"),
                                           type, item.title, recording.formattedDuration,
                                           status?.title ?? String(localized: "已转写"), timestamp)
                        rowContent(status: status, duration: recording.formattedDuration, label: label)
                    case .quickNote(let note):
                        let summarized = !note.decryptedSummaryText.isEmpty
                        let status = LibraryRowStatus.resolve(transcription: nil, hasSummary: summarized, todoCount: todoCount)
                        let type = note.isImageNote ? String(localized: "图片笔记") : String(localized: "文字笔记")
                        let summary = summarized ? String(localized: "已总结") : String(localized: "未总结")
                        let state = todoCount > 0
                            ? String(format: String(localized: "已拆待办 %lld 条，%@"), todoCount, summary) : summary
                        let label = String(format: String(localized: "%@ %@，%@，创建于 %@"), type, item.title, state, timestamp)
                        rowContent(status: status, duration: nil, label: label)
                    }
                }
                if let hit {
                    Text(verbatim: hit.snippet)
                        .font(.callout)
                        .foregroundStyle(metadataStyle)
                        .lineLimit(2)
                    if let seconds = hit.seconds, case .recording(let recording) = item {
                        Button {
                            onLocate(.init(recordingID: recording.id, seconds: seconds))
                        } label: {
                            Label("定位原文", systemImage: "play.circle")
                            Text(verbatim: seconds.formattedAsDuration()).monospacedDigit()
                        }
                        .buttonStyle(.borderless)
                        .font(.callout)
                    }
                }
            }
        }
        .padding(.vertical, 5)
    }

    private var timestamp: String { DateFormatters.listRowTimestamp.string(from: item.createdAt) }

    private var titleEditor: some View {
        TextField("标题", text: $draft)
            .font(.body.weight(.medium))
            .textFieldStyle(.roundedBorder)
            .focused($editing)
            .onAppear {
                draft = item.title
                editing = true
            }
            .onSubmit {
                let title = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty && title != item.title { onRename(title) }
                editingItemID = nil
            }
            .onExitCommand { editingItemID = nil }
    }

    private func rowContent(status: LibraryRowStatus?, duration: String?, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .help(item.title)
                    .onTapGesture(count: 2) { editingItemID = item.id }
                if item.isHidden {
                    Image(systemName: "eye.slash").font(.callout)
                }
            }
            .foregroundStyle(item.isHidden ? metadataStyle : AnyShapeStyle(.primary))
            HStack(spacing: 8) {
                if let status {
                    statusLabel(status)
                }
                if let duration {
                    Text(duration).monospacedDigit().fixedSize()
                } else if hit == nil, case .quickNote(let note) = item {
                    let content = note.decryptedTextContent
                    let preview = content.isEmpty && note.isImageNote ? note.decryptedOcrText : content
                    if !preview.isEmpty {
                        Text(verbatim: String(preview.prefix(20))).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                ViewThatFits(in: .horizontal) {
                    Text(item.createdAt, format: .dateTime.month().day().hour().minute())
                    Text(item.createdAt, format: .dateTime.month(.defaultDigits).day())
                }
                .lineLimit(1)
                .layoutPriority(1)
                .help(timestamp)
            }
            .font(.subheadline)
            .foregroundStyle(metadataStyle)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(item.isHidden ? Text("隐藏条目") : Text(verbatim: ""))
        .accessibilityAction(named: Text("重命名")) { editingItemID = item.id }
    }

    private func statusLabel(_ status: LibraryRowStatus) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                Image(systemName: status.symbol)
                Text(status.title)
            }
            .fixedSize()
            HStack(spacing: 3) {
                Image(systemName: status.symbol)
                if case .todos(let count) = status { Text(count, format: .number) }
            }
            .fixedSize()
        }
        .fontWeight(.medium)
        .foregroundStyle(status == .failed && !isSelected ? AnyShapeStyle(EntryColor.audio) : metadataStyle)
        .help(status.title)
    }
}

// MARK: - 新建快捷笔记 Sheet
struct CreateQuickNoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var textContent = ""
    @State private var saveError: String?
    @FocusState private var editorFocused: Bool
    let onCreate: (String) -> String?
    let onCreateFromClipboard: () -> String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("新建快捷笔记", systemImage: "square.and.pencil")
                    .font(.title2.weight(.semibold))
                Spacer()
                Text("\(textContent.count) 字")
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(EntryColor.metadata)
            }

            TextEditor(text: $textContent)
                .font(.body)
                .scrollContentBackground(.hidden)
                .focused($editorFocused)
                .accessibilityLabel("文字内容")
                .accessibilityIdentifier("newNote.editor")
                .frame(minHeight: 160)
                .padding(10)
                .background(.background, in: RoundedRectangle(cornerRadius: 8))
                .overlay(alignment: .topLeading) {
                    if textContent.isEmpty {
                        Text("粘贴通知文字或会议纪要")
                            .foregroundStyle(EntryColor.metadata)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 10)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(editorFocused ? Color.accentColor : Color.secondary,
                                      lineWidth: editorFocused ? 2 : 1)
                        .allowsHitTesting(false)
                }

            if let saveError {
                Label(saveError, systemImage: "exclamationmark.triangle")
                    .accessibilityIdentifier("newNote.saveError")
                    .fixedSize(horizontal: false, vertical: true)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    clipboardAction.fixedSize()
                    Spacer(minLength: 8)
                    confirmationActions.fixedSize()
                }
                VStack(alignment: .leading, spacing: 10) {
                    clipboardAction
                    confirmationActions.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .padding(20)
        .onAppear { editorFocused = true }
    }

    private var clipboardAction: some View {
        Button("从剪贴板新建笔记", systemImage: "doc.on.clipboard") {
            saveError = onCreateFromClipboard()
        }
        .buttonStyle(.borderless)
        // 剪贴板入口会另建笔记并关闭面板，不应覆盖正在输入的草稿。
        .disabled(!textContent.isEmpty)
    }

    private var confirmationActions: some View {
        HStack(spacing: 8) {
            Button("取消", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("保存") { saveError = onCreate(textContent) }
                .keyboardShortcut(.return, modifiers: .command)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("newNote.save")
                .disabled(textContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}
