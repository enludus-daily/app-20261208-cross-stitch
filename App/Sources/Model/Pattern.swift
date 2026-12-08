import Foundation

/// 手がかりの 1 つ：色（threads の番号、1 から）と、続けて縫う目の数
struct Clue: Equatable, Hashable, Sendable {
    var color: Int
    var length: Int
}

/// 図案の大きさ＝むずかしさ
enum Tier: Int, CaseIterable, Sendable, Codable {
    case small = 10, medium = 15, large = 20

    var label: String {
        switch self {
        case .small: tr("やさしい", "Easy")
        case .medium: tr("ふつう", "Medium")
        case .large: tr("むずかしい", "Hard")
        }
    }
}

/// 図案。art は 1 行 1 文字列（. は縫わない、ほかは色糸の記号）
struct Pattern: Identifiable, Equatable, Sendable {
    let id: String
    let ja: String
    let en: String
    let seasonal: Bool
    let threads: [ThreadColor]
    let size: Int
    /// 正解。0 は縫わない、1... は threads の番号（1 から）
    let cells: [Int]
    let rowClues: [[Clue]]
    let colClues: [[Clue]]

    init(id: String, ja: String, en: String, seasonal: Bool, threads: [ThreadColor], art: [String]) {
        self.id = id
        self.ja = ja
        self.en = en
        self.seasonal = seasonal
        self.threads = threads
        let size = art.count
        self.size = size
        // 記号は gen.py で並べた順（threads と同じ順）
        let symbols = Pattern.symbols(for: threads)
        var cells: [Int] = []
        for row in art {
            for ch in row {
                cells.append(symbols[ch] ?? 0)
            }
        }
        self.cells = cells
        self.rowClues = (0..<size).map { r in Pattern.clues((0..<size).map { cells[r * size + $0] }) }
        self.colClues = (0..<size).map { c in Pattern.clues((0..<size).map { cells[$0 * size + c] }) }
    }

    static let symbolOf: [ThreadColor: Character] = [
        .rose: "r", .blush: "p", .terracotta: "o", .mustard: "y", .sage: "g", .forest: "G", .cornflower: "b",
        .navy: "n", .lavender: "l", .walnut: "w", .charcoal: "k", .teal: "t", .sky: "s", .silver: "e",
    ]

    static func symbols(for threads: [ThreadColor]) -> [Character: Int] {
        var out: [Character: Int] = [:]
        for (i, t) in threads.enumerated() {
            if let s = symbolOf[t] { out[s] = i + 1 }
        }
        return out
    }

    var name: String { Lang.isJapanese ? ja : en }
    var tier: Tier { Tier(rawValue: size) ?? .small }
    var cellCount: Int { size * size }
    var stitchCount: Int { cells.filter { $0 > 0 }.count }

    func thread(_ index: Int) -> ThreadColor? {
        index >= 1 && index <= threads.count ? threads[index - 1] : nil
    }

    func value(row: Int, col: Int) -> Int { cells[row * size + col] }

    /// 列（行）の値から手がかりを作る
    static func clues(_ line: [Int]) -> [Clue] {
        var out: [Clue] = []
        var prev = 0
        for v in line {
            if v == 0 { prev = 0; continue }
            if v == prev, let last = out.indices.last {
                out[last].length += 1
            } else {
                out.append(Clue(color: v, length: 1))
            }
            prev = v
        }
        return out
    }
}

enum Catalog {
    static let all: [Pattern] = PatternData.all
    static let byID: [String: Pattern] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static func pattern(_ id: String) -> Pattern? { byID[id] }

    /// 無料で縫える図案集（やさしい図案の最初の 20 枚。季節の図案は Pro）
    static let freeIDs: Set<String> = Set(all.filter { $0.tier == .small && !$0.seasonal }.prefix(20).map(\.id))
    /// 買う前に 1 回試せる Pro の図案
    static let trialID = "lighthouse"

    static func pool(_ tier: Tier) -> [Pattern] { all.filter { $0.tier == tier } }
}
