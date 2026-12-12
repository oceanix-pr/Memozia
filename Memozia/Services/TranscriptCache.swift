import Foundation

/// 界面与 PDF 共用的块结构。只携带值，可在后台解析并跨 actor 传递。
indirect enum TranscriptBlock: Equatable, Sendable {
    case heading(level: Int, text: String)
    case paragraph(text: String)
    case bulletItem(text: String, depth: Int = 0, checked: Bool? = nil)
    case numberedItem(number: Int, text: String, depth: Int = 0)
    case codeBlock(text: String)
    case quote(blocks: [TranscriptBlock])
    case table(MarkdownTable)
    case divider

    var contentByteCount: Int {
        switch self {
        case .heading(_, let text), .paragraph(let text), .bulletItem(let text, _, _),
             .numberedItem(_, let text, _), .codeBlock(let text):
            return text.utf8.count
        case .quote(let blocks):
            return blocks.reduce(0) { $0 + $1.contentByteCount }
        case .table(let table):
            return table.rows.reduce(0) { $0 + $1.reduce(0) { $0 + $1.utf8.count } }
        case .divider:
            return 0
        }
    }
}

struct MarkdownTable: Equatable, Sendable {
    enum Alignment: Equatable, Sendable {
        case leading, center, trailing
    }

    /// 首行为表头；空单元格保留，所有行按表头列数补齐或截断。
    let rows: [[String]]
    let alignments: [Alignment]
    var columnCount: Int { alignments.count }
}

/// 转写、总结与 PDF 的统一块解析器。不访问数据库或 UI。
enum TranscriptMarkdownBuilder {
    /// 取消时返回空结果；不需要取消的同步调用方可使用默认值。
    static func parseBlocks(
        _ markdown: String,
        preservesSoftLineBreaks: Bool = false,
        shouldCancel: @Sendable () -> Bool = { false }
    ) -> [TranscriptBlock] {
        parse(markdown.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n"), nesting: 0,
            preservesSoftLineBreaks: preservesSoftLineBreaks, shouldCancel: shouldCancel)
    }

    private static func parse(
        _ markdown: String,
        nesting: Int,
        preservesSoftLineBreaks: Bool,
        shouldCancel: @Sendable () -> Bool
    ) -> [TranscriptBlock] {
        // 限制引用递归深度，异常生成的内容也不会耗尽调用栈。
        guard nesting < 32 else { return [.paragraph(text: markdown)] }
        let lines = markdown.components(separatedBy: "\n")
        var blocks: [TranscriptBlock] = []
        var paragraph: [String] = []
        var index = 0

        func flushParagraph() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(text: joinLines(paragraph, preservesSoftLineBreaks: preservesSoftLineBreaks)))
                paragraph.removeAll(keepingCapacity: true)
            }
        }

        while index < lines.count {
            if shouldCancel() { return [] }
            let raw = lines[index]
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                flushParagraph()
                index += 1
                continue
            }

            if let fence = openingFence(raw) {
                flushParagraph()
                var code: [String] = []
                index += 1
                while index < lines.count {
                    if shouldCancel() { return [] }
                    let line = lines[index]
                    if closesFence(line, character: fence.character, count: fence.count) {
                        index += 1
                        break
                    }
                    // 只去掉开启围栏自身的缩进，其余代码空白属于原文。
                    let spaces = line.prefix(while: { $0 == " " }).count
                    code.append(String(line.dropFirst(min(spaces, fence.indent))))
                    index += 1
                }
                blocks.append(.codeBlock(text: code.joined(separator: "\n")))
                continue
            }

            if let heading = heading(trimmed) {
                flushParagraph()
                blocks.append(.heading(level: heading.level, text: heading.text))
                index += 1
                continue
            }

            if index + 1 < lines.count,
               let header = tableCells(raw),
               let separators = tableCells(lines[index + 1]),
               header.count == separators.count,
               let alignments = tableAlignments(separators) {
                flushParagraph()
                var rows = [header]
                index += 2
                while index < lines.count, var cells = tableCells(lines[index]) {
                    if shouldCancel() { return [] }
                    if cells.count < header.count {
                        cells.append(contentsOf: repeatElement("", count: header.count - cells.count))
                    } else if cells.count > header.count {
                        cells.removeLast(cells.count - header.count)
                    }
                    rows.append(cells)
                    index += 1
                }
                blocks.append(.table(MarkdownTable(rows: rows, alignments: alignments)))
                continue
            }

            if let level = setextLevel(trimmed), !paragraph.isEmpty {
                blocks.append(.heading(level: level, text: joinLines(paragraph, preservesSoftLineBreaks: preservesSoftLineBreaks)))
                paragraph.removeAll(keepingCapacity: true)
                index += 1
                continue
            }

            if isRule(trimmed) {
                flushParagraph()
                blocks.append(.divider)
                index += 1
                continue
            }

            if trimmed.hasPrefix(">") {
                flushParagraph()
                var quoted: [String] = []
                while index < lines.count {
                    if shouldCancel() { return [] }
                    let line = lines[index].trimmingCharacters(in: .whitespaces)
                    guard line.hasPrefix(">") else { break }
                    var content = String(line.dropFirst())
                    if content.hasPrefix(" ") { content.removeFirst() }
                    quoted.append(content)
                    index += 1
                }
                let quotedBlocks = parse(quoted.joined(separator: "\n"), nesting: nesting + 1,
                    preservesSoftLineBreaks: preservesSoftLineBreaks, shouldCancel: shouldCancel)
                blocks.append(.quote(blocks: quotedBlocks))
                continue
            }

            if let item = listItem(raw) {
                flushParagraph()
                blocks.append(item)
                index += 1
                // 缩进的普通续行归入当前列表项，保留嵌套列表/围栏供下一轮处理。
                var continuation: [String] = []
                let indent = indentation(raw)
                while index < lines.count,
                      indentation(lines[index]) > indent,
                      !lines[index].trimmingCharacters(in: .whitespaces).isEmpty,
                      listItem(lines[index]) == nil,
                      openingFence(lines[index]) == nil {
                    if shouldCancel() { return [] }
                    continuation.append(lines[index].trimmingCharacters(in: .whitespaces))
                    index += 1
                }
                if !continuation.isEmpty {
                    let extra = joinLines(continuation, preservesSoftLineBreaks: preservesSoftLineBreaks)
                    switch item {
                    case .bulletItem(var content, let depth, let checked):
                        appendLine(extra, to: &content, lineBreak: preservesSoftLineBreaks)
                        blocks[blocks.count - 1] = .bulletItem(text: content, depth: depth, checked: checked)
                    case .numberedItem(let number, var content, let depth):
                        appendLine(extra, to: &content, lineBreak: preservesSoftLineBreaks)
                        blocks[blocks.count - 1] = .numberedItem(number: number, text: content, depth: depth)
                    default: break
                    }
                }
                continue
            }

            paragraph.append(raw)
            index += 1
        }
        flushParagraph()
        return blocks
    }

    private static func heading(_ line: String) -> (level: Int, text: String)? {
        let count = line.prefix(while: { $0 == "#" }).count
        guard (1...6).contains(count) else { return nil }
        let rest = line.dropFirst(count)
        guard rest.isEmpty || rest.first == " " || rest.first == "\t" else { return nil }
        var text = rest.trimmingCharacters(in: .whitespaces)
        let closing = text.reversed().prefix(while: { $0 == "#" }).count
        if closing > 0 {
            let prefix = text.dropLast(closing)
            if prefix.isEmpty || prefix.last == " " || prefix.last == "\t" {
                text = prefix.trimmingCharacters(in: .whitespaces)
            }
        }
        return (count, text)
    }

    private static func setextLevel(_ line: String) -> Int? {
        if !line.isEmpty && line.allSatisfy({ $0 == "=" }) { return 1 }
        if !line.isEmpty && line.allSatisfy({ $0 == "-" }) { return 2 }
        return nil
    }

    private static func isRule(_ line: String) -> Bool {
        let marks = line.filter { $0 != " " && $0 != "\t" }
        return marks.count >= 3 && ["-", "*", "_"].contains(String(marks.prefix(1)))
            && marks.allSatisfy { $0 == marks.first }
    }

    private static func openingFence(_ line: String) -> (character: Character, count: Int, indent: Int)? {
        let indent = line.prefix(while: { $0 == " " }).count
        guard indent <= 3 else { return nil }
        let text = line.dropFirst(indent)
        guard let first = text.first, first == "`" || first == "~" else { return nil }
        let count = text.prefix(while: { $0 == first }).count
        guard count >= 3 else { return nil }
        if first == "`" && text.dropFirst(count).contains("`") { return nil }
        return (first, count, indent)
    }

    private static func closesFence(_ line: String, character: Character, count: Int) -> Bool {
        let indent = line.prefix(while: { $0 == " " }).count
        guard indent <= 3 else { return false }
        let text = line.dropFirst(indent)
        let marks = text.prefix(while: { $0 == character }).count
        return marks >= count && text.dropFirst(marks).allSatisfy { $0 == " " || $0 == "\t" }
    }

    /// 外围竖线可省略；转义竖线属于单元格内容，而非列分隔符。
    private static func tableCells(_ line: String) -> [String]? {
        guard line.utf8.contains(UInt8(ascii: "|")) else { return nil }
        let text = line.trimmingCharacters(in: .whitespaces)
        var cells: [String] = []
        var cell = ""
        var escaped = false
        var hasPipe = false
        var endsWithDelimiter = false
        for character in text {
            if escaped {
                if character != "|" { cell.append("\\") }
                cell.append(character)
                escaped = false
                endsWithDelimiter = false
            } else if character == "\\" {
                escaped = true
                endsWithDelimiter = false
            } else if character == "|" {
                cells.append(cell.trimmingCharacters(in: .whitespaces))
                cell = ""
                hasPipe = true
                endsWithDelimiter = true
            } else {
                cell.append(character)
                endsWithDelimiter = false
            }
        }
        if escaped { cell.append("\\") }
        guard hasPipe else { return nil }
        cells.append(cell.trimmingCharacters(in: .whitespaces))
        if text.hasPrefix("|") { cells.removeFirst() }
        if endsWithDelimiter { cells.removeLast() }
        return cells.isEmpty ? nil : cells
    }

    private static func tableAlignments(_ cells: [String]) -> [MarkdownTable.Alignment]? {
        var result: [MarkdownTable.Alignment] = []
        for cell in cells {
            var marks = cell
            let leading = marks.hasPrefix(":")
            let trailing = marks.hasSuffix(":")
            if leading { marks.removeFirst() }
            if trailing && !marks.isEmpty { marks.removeLast() }
            guard !marks.isEmpty, marks.allSatisfy({ $0 == "-" }) else { return nil }
            result.append(trailing ? (leading ? .center : .trailing) : .leading)
        }
        return result.isEmpty ? nil : result
    }

    private static func indentation(_ line: String) -> Int {
        line.prefix(while: { $0 == " " || $0 == "\t" }).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
    }

    private static func listItem(_ line: String) -> TranscriptBlock? {
        let depth = min(16, indentation(line) / 2)
        let body = line.trimmingCharacters(in: .whitespaces)
        if let first = body.first, "-*+".contains(first),
           body.dropFirst().first == " " || body.dropFirst().first == "\t" {
            var text = body.dropFirst(2).trimmingCharacters(in: .whitespaces)
            var checked: Bool?
            if text.hasPrefix("[ ]") || text.hasPrefix("[x]") || text.hasPrefix("[X]") {
                let rest = text.dropFirst(3)
                if rest.isEmpty || rest.first == " " || rest.first == "\t" {
                    checked = !text.hasPrefix("[ ]")
                    text = rest.trimmingCharacters(in: .whitespaces)
                }
            }
            return .bulletItem(text: text, depth: depth, checked: checked)
        }
        let digits = body.prefix(while: { $0.isASCII && $0.isNumber })
        guard !digits.isEmpty, digits.count <= 9, let number = Int(digits) else { return nil }
        let rest = body.dropFirst(digits.count)
        guard let first = rest.first, first == "." || first == ")",
              rest.dropFirst().first == " " || rest.dropFirst().first == "\t" else { return nil }
        return .numberedItem(number: number, text: rest.dropFirst(2).trimmingCharacters(in: .whitespaces), depth: depth)
    }

    private static func joinLines(_ lines: [String], preservesSoftLineBreaks: Bool) -> String {
        var result = ""
        var hardBreak = false
        for raw in lines {
            var text = raw.trimmingCharacters(in: .whitespaces)
            let escapedBreak = raw.reversed().prefix(while: { $0 == "\\" }).count % 2 == 1
            let nextHardBreak = raw.hasSuffix("  ") || escapedBreak
            if escapedBreak { text = String(text.dropLast()) }
            appendLine(text, to: &result, lineBreak: hardBreak || preservesSoftLineBreaks)
            hardBreak = nextHardBreak
        }
        return result
    }

    /// 原地追加，避免每个软换行都复制整个段落前缀。
    private static func appendLine(_ text: String, to result: inout String, lineBreak: Bool) {
        if let last = result.last {
            if lineBreak {
                result.append("\n")
            } else if let first = text.first, !last.isCJKLike, !first.isCJKLike {
                result.append(" ")
            }
        }
        result.append(text)
    }

    /// 片段渲染数据（解密前的最小信息，Sendable 可跨并发域传递）
    struct SegmentData: Sendable {
        let timeRange: String
        /// 片段起始秒数，用于生成点击播放链接（Memozia://seek/<startTime>）
        let startTime: TimeInterval
        let speaker: String?
        let encryptedText: String
    }

    /// 只接收已排序的值快照。解析和解密继承视图任务的取消状态。
    @concurrent
    static func build(from segments: [AudioRecording.TranscriptSnapshotItem]) async throws -> TranscriptCacheEntry {
        try Task.checkCancellation()
        var clean = ""
        var linked = ""
        if segments.count == 1, let only = segments.first {
            // 整篇编辑后只有一个片段，原文已经是 Markdown。
            clean = EncryptionService.decryptSafely(only.rawText)
            linked = clean
        } else {
            for (index, segment) in segments.enumerated() {
                try Task.checkCancellation()
                if index > 0 {
                    clean += "\n\n---\n\n"
                    linked += "\n\n---\n\n"
                }
                let heading = timeHeading(segment)
                let body = segmentBody(segment, text: EncryptionService.decryptSafely(segment.rawText))
                clean += heading
                clean += body
                linked += "[\(heading)](Memozia://seek/\(segment.startTime))"
                linked += body
            }
        }
        try Task.checkCancellation()
        let blocks = parseBlocks(linked, shouldCancel: { Task.isCancelled })
        try Task.checkCancellation()
        return TranscriptCacheEntry(markdown: clean, blocks: blocks)
    }

    @concurrent
    static func search(_ query: String, in segments: [AudioRecording.TranscriptSnapshotItem]) async throws -> [String] {
        guard !query.isEmpty else { return [] }
        var matches: [String] = []
        for segment in segments {
            try Task.checkCancellation()
            let text = EncryptionService.decryptSafely(segment.rawText)
            guard text.localizedCaseInsensitiveContains(query)
                    || segment.speaker?.localizedCaseInsensitiveContains(query) == true else { continue }
            let link = "[\(timeHeading(segment))](Memozia://seek/\(segment.startTime))"
            matches.append(link + segmentBody(segment, text: text))
        }
        try Task.checkCancellation()
        return matches
    }

    private static func timeHeading(_ segment: AudioRecording.TranscriptSnapshotItem) -> String {
        let start = segment.startTime.formattedAsDuration(fractionDigits: 1)
        let end = segment.endTime.formattedAsDuration(fractionDigits: 1)
        return "**\(start) - \(end)**"
    }

    private static func segmentBody(_ segment: AudioRecording.TranscriptSnapshotItem, text: String) -> String {
        if let speaker = segment.speaker, !speaker.isEmpty { return " · **\(speaker)**\n\n\(text)" }
        return "\n\n\(text)"
    }
}

/// 转写渲染缓存条目
struct TranscriptCacheEntry: Sendable {
    let markdown: String
    let blocks: [TranscriptBlock]
}

/// 每条录音只缓存一份。磁盘对账也会修改转写时间，不依赖某个窗口的 ViewModel。
enum TranscriptCache {
    struct Key: Equatable, Sendable {
        let recordingID: UUID
        let modifiedAt: Date?
    }

    private actor Store {
        /// 明文总缓存上限（约 64MB）：长会议转写单条可达几 MB，无上限时
        /// 浏览过的每条录音的整篇 markdown + 解析块会常驻内存
        static let totalCostLimit = 64 * 1024 * 1024
        /// 条目数上限（次要闸门）：避免大量小转写堆积成几百个字典项
        static let countLimit = 24

        private struct Slot {
            let modifiedAt: Date?
            let entry: TranscriptCacheEntry
            let cost: Int
            var usedAt: UInt64
        }

        private var slots: [UUID: Slot] = [:]
        private var totalCost = 0
        private var clock: UInt64 = 0

        func entry(for key: Key) -> TranscriptCacheEntry? {
            guard var slot = slots[key.recordingID], slot.modifiedAt == key.modifiedAt else { return nil }
            clock += 1
            slot.usedAt = clock
            slots[key.recordingID] = slot
            return slot.entry
        }

        func insert(_ entry: TranscriptCacheEntry, for key: Key) {
            guard !Task.isCancelled else { return }
            let cost = Self.estimateCost(of: entry)
            guard !Task.isCancelled else { return }
            clock += 1
            let slot = Slot(modifiedAt: key.modifiedAt, entry: entry, cost: cost, usedAt: clock)
            if let old = slots.updateValue(slot, forKey: key.recordingID) {
                totalCost -= old.cost
            }
            totalCost += cost
            evictIfNeeded()
        }

        func remove(_ id: UUID) {
            guard let old = slots.removeValue(forKey: id) else { return }
            totalCost -= old.cost
        }

        /// 代价估算 = markdown 明文 + 各块文本的 UTF8 字节数（两者内容基本重叠，
        /// 块不另外计入会让上限虚高一倍）
        static func estimateCost(of entry: TranscriptCacheEntry) -> Int {
            let blockBytes = entry.blocks.reduce(0) { $0 + $1.contentByteCount }
            return entry.markdown.utf8.count + blockBytes + 64
        }

        private func evictIfNeeded() {
            // 至少保留一条：当前正在看的录音若被自己刚插入的条目逐出，会变成
            // “每次刷新都重建缓存”的更糟循环
            while slots.count > 1, slots.count > Self.countLimit || totalCost > Self.totalCostLimit {
                // 逐出最久未用；已无条目可逐时停手（单条超大也至少保留一条，
                // 否则当前正在看的录音会反复重建缓存）
                guard let oldest = slots.min(by: { $0.value.usedAt < $1.value.usedAt }) else { return }
                totalCost -= oldest.value.cost
                slots.removeValue(forKey: oldest.key)
            }
        }
    }

    private static let store = Store()

    static func entry(for key: Key) async -> TranscriptCacheEntry? {
        await store.entry(for: key)
    }

    static func insert(entry: TranscriptCacheEntry, for key: Key) async {
        await store.insert(entry, for: key)
    }

    /// 写路径失效入口（转写完成/片段编辑/撤销/声纹改名等）
    static func invalidate(recordingID: UUID) async {
        await store.remove(recordingID)
    }
}

private extension Character {
    var isCJKLike: Bool {
        unicodeScalars.contains {
            (0x2E80...0x9FFF).contains($0.value) || (0xAC00...0xD7AF).contains($0.value)
                || (0xFF00...0xFFEF).contains($0.value)
        }
    }
}
