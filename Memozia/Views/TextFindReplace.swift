import SwiftUI
#if os(macOS)
import AppKit

// MARK: - 文本编辑区查找/替换支持

/// 编辑模式 TextEditor 的查找（⌘F）与替换（⌘R）支持。
///
/// 能力：
/// - 全部匹配高亮（使用 NSLayoutManager 临时属性；TextKit 2 无旧版
///   layoutManager 时自动降级为仅选中高亮）
/// - 上一个/下一个匹配导航（⌘G / ⇧⌘G），当前匹配以系统选中态高亮并滚动到可见
/// - 替换当前项 / 全部替换
///
/// 实现要点：SwiftUI TextEditor 不暴露底层平台视图，通过零尺寸锚点视图自省——
/// 锚点与 TextEditor 同层级根，自根向下深度优先找到唯一的编辑器实例
/// （macOS 过滤 isFieldEditor，避免误抓查找框的 field editor）。
struct TextEditorFindReplace: ViewModifier {

    enum Mode: Equatable {
        case find      // ⌘F：仅查找
        case replace   // ⌘R：查找 + 替换
    }

    /// 编辑草稿（计数/替换/高亮的直接目标）
    @Binding var text: String

    @State private var mode: Mode?
    @State private var searchText = ""
    @State private var replaceText = ""
    @State private var caseSensitive = false
    /// 当前定位的匹配序号
    @State private var currentIndex = 0
    @FocusState private var searchFieldFocused: Bool
    /// 底层编辑器弱引用（SwiftUI 可能重建视图，引用失效时重新自省）
    @State private var editorBox = FindReplaceEditor()

    @State private var matches: FindReplaceMatches?
    @State private var highlightTask: Task<Void, Never>?
    @State private var selectAfterReplacement = false

    private var matchCount: Int { matches?.ranges.count ?? 0 }

    /// "x/y" 计数（无匹配时给文字提示）
    private var matchCountLabel: String {
        guard matches != nil else { return "" }
        if matchCount == 0 { return String(localized: "无匹配") }
        return "\(min(currentIndex + 1, matchCount))/\(matchCount)"
    }

    func body(content: Content) -> some View {
        // 查找条悬浮于编辑器上方（overlay 不占布局空间，编辑框高度不变，
        // 避免 ⌘R 展开更高查找条时 TextEditor 被压缩）；与 Xcode/浏览器一致，
        // 打开期间短暂遮挡首行，关闭即恢复
        content
            // 自省锚点：放在 TextEditor 背后，与其共享层级根
            .background(EditorAnchor(box: editorBox))
            .overlay(alignment: .top) {
                if let mode {
                    bar(mode)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                        .padding(.horizontal, 4)
                        .padding(.top, 2)
                }
            }
            .background(shortcutCarriers)
            .onChange(of: searchText) { scheduleHighlightRefresh(navigateToFirst: true) }
            .onChange(of: caseSensitive) { scheduleHighlightRefresh(navigateToFirst: true) }
            .onChange(of: text) {
                scheduleHighlightRefresh(navigateToFirst: false, select: selectAfterReplacement)
                selectAfterReplacement = false
            }
            .onChange(of: mode, initial: true) {
                if mode == nil { stopHighlighting() }
                else { scheduleHighlightRefresh(navigateToFirst: false) }
            }
            .onDisappear { stopHighlighting() }
    }

    // MARK: - 查找/替换条

    @ViewBuilder
    private func bar(_ mode: Mode) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextField(String(localized: "查找"), text: $searchText)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)
                .frame(width: 150)
                .focused($searchFieldFocused)
                .onSubmit { nextMatch() }

            Text(matchCountLabel)
                .font(.caption)
                .foregroundStyle(
                    searchText.isEmpty || matchCount > 0
                        ? AnyShapeStyle(.secondary)
                        : AnyShapeStyle(.orange)
                )
                .monospacedDigit()
                .frame(minWidth: 52, alignment: .leading)

            // 大小写敏感开关
            Button {
                caseSensitive.toggle()
            } label: {
                Text("Aa")
                    .font(.caption)
                    .fontWeight(caseSensitive ? .bold : .regular)
                    .frame(minWidth: 28, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(caseSensitive
                ? String(localized: "区分大小写：开")
                : String(localized: "区分大小写：关"))
            .accessibilityLabel(Text("区分大小写"))

            // 上一个/下一个匹配导航
            Button {
                prevMatch()
            } label: {
                Image(systemName: "chevron.up")
                    .frame(minWidth: 28, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(matchCount == 0)
            .help(String(localized: "上一个匹配"))
            .accessibilityLabel(Text("上一个匹配"))

            Button {
                nextMatch()
            } label: {
                Image(systemName: "chevron.down")
                    .frame(minWidth: 28, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(matchCount == 0)
            .help(String(localized: "下一个匹配"))
            .accessibilityLabel(Text("下一个匹配"))

            if mode == .replace {
                Divider().frame(height: 14)

                TextField(String(localized: "替换为"), text: $replaceText)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .frame(width: 150)
                    .onSubmit { replaceCurrent() }

                Button(String(localized: "替换")) { replaceCurrent() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(matchCount == 0)
                    .help(String(localized: "替换当前匹配项"))

                Button(String(localized: "全部替换")) { replaceAll() }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(matchCount == 0)
                    .help(String(localized: "替换全部匹配项"))
            }

            Spacer(minLength: 4)

            Button {
                close()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 28, minHeight: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help(String(localized: "关闭查找"))
            // .help 只提供鼠标 tooltip；补语义标签供 VoiceOver 使用
            .accessibilityLabel(Text("关闭查找"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.bar)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(.quaternary, lineWidth: 1)
        )
        .onAppear {
            // 打开后焦点进查找框，可直接输入
            searchFieldFocused = true
        }
    }

    /// 快捷键承载（零尺寸隐藏按钮）：编辑视图挂载期间 ⌘F/⌘R/⌘G/⇧⌘G 生效
    @ViewBuilder
    private var shortcutCarriers: some View {
        Group {
            Button("") { begin(.find) }
                .keyboardShortcut("f", modifiers: .command)
            Button("") { begin(.replace) }
                .keyboardShortcut("r", modifiers: .command)
            Button("") { nextMatch() }
                .keyboardShortcut("g", modifiers: .command)
            Button("") { prevMatch() }
                .keyboardShortcut("g", modifiers: [.command, .shift])
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - 导航与替换

    private func begin(_ newMode: Mode) {
        withAnimation(.easeInOut(duration: 0.15)) {
            mode = newMode
        }
        searchFieldFocused = true
    }

    @MainActor
    private func close() {
        withAnimation(.easeInOut(duration: 0.15)) {
            mode = nil
        }
    }

    /// 用户可在防抖尚未结束时按回车或执行替换。操作必须对应此刻的草稿和查找条件。
    private func currentMatches() -> FindReplaceMatches {
        if let matches, matches.isCurrent(text: text, pattern: searchText, caseSensitive: caseSensitive) {
            return matches
        }
        return FindReplaceMatches(text: text, pattern: searchText, caseSensitive: caseSensitive)
    }

    /// 定位到指定匹配：更新序号、刷新高亮（当前项橙色区分）、
    /// 选中当前匹配并滚动到可见行
    @MainActor
    private func goToMatch(_ index: Int) {
        guard !searchText.isEmpty else { return }
        let result = currentMatches()
        let count = result.ranges.count
        guard count > 0 else { return }
        currentIndex = index < 0 ? count - 1 : (index >= count ? 0 : index)
        if mode != nil {
            highlightTask?.cancel()
            matches = result
        }
        editorBox.show(result, current: currentIndex, highlight: mode != nil, select: true)
    }

    @MainActor
    private func nextMatch() {
        goToMatch(currentIndex + 1)
    }

    @MainActor
    private func prevMatch() {
        goToMatch(currentIndex - 1)
    }

    /// 替换当前定位的匹配项，随后自动定位到下一处（替换并查找的常见行为）
    @MainActor
    private func replaceCurrent() {
        let ranges = currentMatches().ranges
        guard !ranges.isEmpty else { return }
        let idx = min(currentIndex, ranges.count - 1)
        guard let range = Range(ranges[idx], in: text) else { return }
        // 绑定更新后由同一个刷新任务定位，避免额外任务在编辑器关闭后再写选区。
        let unchanged = text[range] == replaceText
        selectAfterReplacement = !unchanged
        text.replaceSubrange(range, with: replaceText)
        if unchanged { scheduleHighlightRefresh(navigateToFirst: false, select: true) }
    }

    @MainActor
    private func replaceAll() {
        guard !searchText.isEmpty else { return }
        text = text.replacingOccurrences(of: searchText, with: replaceText,
                                         options: caseSensitive ? [] : [.caseInsensitive])
    }

    // MARK: - 匹配与高亮

    private func stopHighlighting() {
        highlightTask?.cancel()
        highlightTask = nil
        matches = nil
        selectAfterReplacement = false
        editorBox.clearHighlights()
    }

    private func scheduleHighlightRefresh(navigateToFirst: Bool, select: Bool = false) {
        guard mode != nil else { return }
        // 防抖结束前也可能按回车替换，不能沿用上一组结果的序号。
        if navigateToFirst { currentIndex = 0 }
        highlightTask?.cancel()
        guard !searchText.isEmpty else { stopHighlighting(); return }
        highlightTask = Task { @MainActor in
            if !select {
                do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
            }
            guard !Task.isCancelled else { return }
            let result = await FindReplaceMatches.search(text: text, pattern: searchText, caseSensitive: caseSensitive)
            guard !Task.isCancelled, mode != nil,
                  result.isCurrent(text: text, pattern: searchText, caseSensitive: caseSensitive) else { return }
            matches = result
            guard !result.ranges.isEmpty else {
                currentIndex = 0
                editorBox.clearHighlights()
                return
            }
            currentIndex = navigateToFirst ? 0 : min(currentIndex, result.ranges.count - 1)
            editorBox.show(result, current: currentIndex, highlight: true, select: navigateToFirst || select)
        }
    }
}

// MARK: - 平台编辑器访问（自省）

/// 底层编辑器弱引用盒子：@State 持有；引用失效（SwiftUI 重建平台视图）时
/// 从锚点重新自省，保证导航/高亮始终作用于真实的编辑器实例
@MainActor
final class FindReplaceEditor {
    private weak var textView: NSTextView?
    weak var anchorView: NSView?
    private weak var highlightedLayout: NSLayoutManager?
    private weak var highlightedMatches: FindReplaceMatches?
    private var highlightedIndex = 0

    private func resolveEditor(matching expectedText: String) -> NSTextView? {
        if let tv = textView, tv.window != nil, tv.string.hasSameUTF16(as: expectedText) { return tv }
        guard let anchorView else { return nil }
        let found = Self.findEditor(from: anchorView, matching: expectedText)
        textView = found
        return found
    }

    func show(_ result: FindReplaceMatches, current: Int, highlight: Bool, select: Bool) {
        guard result.ranges.indices.contains(current),
              let editor = resolveEditor(matching: result.text) else { return }
        if highlight, let layout = editor.layoutManager {
            updateHighlights(result, current: current, in: layout)
        }
        if select {
            let range = result.ranges[current]
            editor.selectedRange = range
            editor.scrollRangeToVisible(range)
        }
    }

    func clearHighlights() {
        if let layout = highlightedLayout, let length = layout.textStorage?.length, length > 0 {
            layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: length))
        }
        highlightedLayout = nil
        highlightedMatches = nil
    }

    /// 同一份匹配结果内导航只改变两处颜色。编辑器或正文变化时才重建全部高亮。
    private func updateHighlights(_ result: FindReplaceMatches, current: Int, in layout: NSLayoutManager) {
        let yellow = NSColor.systemYellow.withAlphaComponent(0.45)
        let orange = NSColor.systemOrange.withAlphaComponent(0.65)
        if highlightedLayout === layout, highlightedMatches === result {
            guard highlightedIndex != current else { return }
            layout.addTemporaryAttribute(.backgroundColor, value: yellow, forCharacterRange: result.ranges[highlightedIndex])
        } else {
            clearHighlights()
            for (index, range) in result.ranges.enumerated() where index != current {
                layout.addTemporaryAttribute(.backgroundColor, value: yellow, forCharacterRange: range)
            }
            highlightedLayout = layout
            highlightedMatches = result
        }
        layout.addTemporaryAttribute(.backgroundColor, value: orange, forCharacterRange: result.ranges[current])
        highlightedIndex = current
    }

    /// 自锚点向上爬到最近的 hosting view 为止（不越过到窗口层级），
    /// 只返回与草稿逐码元相同的编辑器，避免把范围应用到另一个更短的文本视图。
    /// （macOS 排除 field editor：查找框聚焦时的临时 NSTextView）
    @MainActor
    private static func findEditor(from anchor: NSView, matching expectedText: String) -> NSTextView? {
        var root = anchor
        while let superview = root.superview {
            root = superview
            if String(describing: type(of: root)).hasPrefix("NSHostingView") { break }
        }
        return findTextView(in: root, matching: expectedText)
    }

    private static func findTextView(in view: NSView, matching text: String) -> NSTextView? {
        if let editor = view as? NSTextView, !editor.isFieldEditor, editor.string.hasSameUTF16(as: text) {
            return editor
        }
        for subview in view.subviews {
            if let found = findTextView(in: subview, matching: text) { return found }
        }
        return nil
    }
}

private struct EditorAnchor: NSViewRepresentable {
    let box: FindReplaceEditor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        box.anchorView = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { box.anchorView = view }
}

extension View {
    /// 为编辑模式的 TextEditor 挂载查找/替换支持（⌘F 查找、⌘R 替换、
    /// ⌘G/⇧⌘G 上一个/下一个匹配；全部匹配高亮 + 替换当前项/全部替换）。
    /// 仅应作用于编辑视图（快捷键随视图挂载生效，退出编辑即失效）
    func textFindReplace(text: Binding<String>) -> some View {
        modifier(TextEditorFindReplace(text: text))
    }
}

private extension String {
    /// 选区依赖 UTF-16 偏移。普通判等会忽略 Unicode 组合形式的差异，
    /// 直接比较 AppKit 的原生表示也能避免逐个读取 UTF-8 字节。
    func hasSameUTF16(as other: String) -> Bool {
        (self as NSString).compare(other, options: .literal) == .orderedSame
    }
}

final class FindReplaceMatches: Sendable {
    let text: String
    let pattern: String
    let caseSensitive: Bool
    let ranges: [NSRange]

    func isCurrent(text: String, pattern: String, caseSensitive: Bool) -> Bool {
        self.caseSensitive == caseSensitive && self.pattern.hasSameUTF16(as: pattern)
            && self.text.hasSameUTF16(as: text)
    }

    @concurrent
    static func search(text: String, pattern: String, caseSensitive: Bool) async -> FindReplaceMatches {
        FindReplaceMatches(text: text, pattern: pattern, caseSensitive: caseSensitive)
    }

    init(text: String, pattern: String, caseSensitive: Bool) {
        self.text = text
        self.pattern = pattern
        self.caseSensitive = caseSensitive
        guard !pattern.isEmpty else { ranges = []; return }

        let options: String.CompareOptions = caseSensitive ? [] : [.caseInsensitive]
        let haystack = text as NSString
        var result: [NSRange] = []
        var searchFrom = 0
        while searchFrom < haystack.length {
            if Task.isCancelled { ranges = []; return }
            let found = haystack.range(of: pattern, options: options,
                range: NSRange(location: searchFrom, length: haystack.length - searchFrom))
            guard found.location != NSNotFound else { break }
            result.append(found)
            searchFrom = found.location + max(1, found.length)
        }
        ranges = result
    }
}
#endif
