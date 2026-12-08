import Foundation

/// マスの印。縫い目（色と、間違えて正しく直したか）か、ばつ
enum Mark: Equatable, Hashable, Sendable {
    case none
    case cross
    case stitch(Int, mended: Bool)

    var isSet: Bool { self != .none }

    var isStitch: Bool {
        if case .stitch = self { return true }
        return false
    }

    /// 保存用の数：0 なし、-1 ばつ、-2 直したばつ、1... 色、101... 直した縫い目
    var code: Int {
        switch self {
        case .none: 0
        case .cross: -1
        case .stitch(let c, let mended): mended ? 100 + c : c
        }
    }

    init(code: Int) {
        switch code {
        case 0: self = .none
        case ..<0: self = .cross
        case 101...: self = .stitch(code - 100, mended: true)
        default: self = .stitch(code, mended: false)
        }
    }
}

/// 道具：その色で縫う / ばつを置く
enum Tool: Equatable, Hashable, Sendable {
    case thread(Int)
    case cross
}

/// 1 マスに置いた結果
enum PlaceResult: Equatable, Sendable {
    /// 置いた（すでに印があった・終わっている盤なら ignored）
    case placed
    case ignored
    /// 間違い。正しい印に直した
    case mistake
}

/// 盤の決まり（画面から切り離してテストする）
struct Board: Equatable, Sendable {
    static let maxMistakes = 3

    let pattern: Pattern
    private(set) var marks: [Mark]
    private(set) var mistakes = 0
    private(set) var hintsUsed = 0
    static let maxHints = 3

    init(pattern: Pattern, marks: [Mark]? = nil, mistakes: Int = 0, hintsUsed: Int = 0) {
        self.pattern = pattern
        if let marks, marks.count == pattern.cellCount {
            self.marks = marks
        } else {
            self.marks = Array(repeating: .none, count: pattern.cellCount)
        }
        self.mistakes = mistakes
        self.hintsUsed = hintsUsed
    }

    var size: Int { pattern.size }
    var isLost: Bool { mistakes >= Board.maxMistakes }
    /// 色の目を全部縫ったら仕上がり（ばつは要らない）
    var isComplete: Bool {
        pattern.cells.indices.allSatisfy { pattern.cells[$0] == 0 || marks[$0] != .none }
    }
    var isOver: Bool { isLost || isComplete }
    var threadsLeft: Int { max(0, Board.maxMistakes - mistakes) }
    var hintsLeft: Int { max(0, Board.maxHints - hintsUsed) }
    var stitched: Int { marks.filter(\.isStitch).count }
    var progress: Double { Double(stitched) / Double(max(1, pattern.stitchCount)) }
    var isStarted: Bool { marks.contains { $0 != .none } }

    func index(_ row: Int, _ col: Int) -> Int { row * size + col }

    @discardableResult
    mutating func place(_ i: Int, tool: Tool) -> PlaceResult {
        guard !isOver, marks.indices.contains(i), marks[i] == .none else { return .ignored }
        let answer = pattern.cells[i]
        switch tool {
        case .thread(let c):
            if answer == c {
                marks[i] = .stitch(c, mended: false)
                return .placed
            }
        case .cross:
            if answer == 0 {
                marks[i] = .cross
                return .placed
            }
        }
        mistakes += 1
        marks[i] = answer == 0 ? .cross : .stitch(answer, mended: true)
        return .mistake
    }

    /// その行（列）の縫い目が全部そろったか
    func rowDone(_ r: Int) -> Bool {
        (0..<size).allSatisfy { c in pattern.value(row: r, col: c) == 0 || marks[index(r, c)] != .none }
    }

    func colDone(_ c: Int) -> Bool {
        (0..<size).allSatisfy { r in pattern.value(row: r, col: c) == 0 || marks[index(r, c)] != .none }
    }

    /// そろった行と列の残りにばつを置く。置いたマスを返す
    @discardableResult
    mutating func crossFinishedLines() -> [Int] {
        var placed: [Int] = []
        for r in 0..<size where rowDone(r) {
            for c in 0..<size where marks[index(r, c)] == .none {
                marks[index(r, c)] = .cross
                placed.append(index(r, c))
            }
        }
        for c in 0..<size where colDone(c) {
            for r in 0..<size where marks[index(r, c)] == .none {
                marks[index(r, c)] = .cross
                placed.append(index(r, c))
            }
        }
        return placed
    }

    /// ヒント：推理で決まる縫い目を 1 列ぶん縫う
    @discardableResult
    mutating func useHint() -> [Int] {
        guard !isOver, hintsLeft > 0 else { return [] }
        let cells = Solver.hint(pattern, marks: marks)
        guard !cells.isEmpty else { return [] }
        hintsUsed += 1
        for i in cells { marks[i] = .stitch(pattern.cells[i], mended: false) }
        return cells
    }

    /// 最後のひと筆を戻す（正しい印だけ。間違いの数は戻らない）
    mutating func undo(_ cells: [Int]) {
        guard !isOver else { return }
        for i in cells {
            if case .stitch(_, mended: true) = marks[i] { continue }
            marks[i] = .none
        }
    }

    /// やり直し（ほどけた・はじめから）
    mutating func reset() {
        marks = Array(repeating: .none, count: pattern.cellCount)
        mistakes = 0
        hintsUsed = 0
    }

    /// 仕上がったら残りにばつ
    mutating func finish() {
        for i in marks.indices where marks[i] == .none { marks[i] = .cross }
    }
}

/// 決まった乱数（テストと見本）
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func double() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

/// 自動の解き手（テストで「うれしい・惜しい」を数字で確かめる）
enum AutoPlayer {
    /// 推理を使わず、空いているマスにでたらめな道具を置く
    static func random(_ pattern: Pattern, seed: UInt64) -> Board {
        var board = Board(pattern: pattern)
        var rng = SeededRandom(seed: seed)
        let tools: [Tool] = [.cross] + (1...pattern.threads.count).map { Tool.thread($0) }
        while !board.isOver {
            let open = board.marks.indices.filter { board.marks[$0] == .none }
            guard let i = open.randomElement(using: &rng), let t = tools.randomElement(using: &rng) else { break }
            board.place(i, tool: t)
        }
        return board
    }

    /// 推理だけで解く（決まったマスだけ置く）。間違いの数を返す盤
    static func logical(_ pattern: Pattern) -> Board {
        var board = Board(pattern: pattern)
        guard let grid = Solver.deduce(pattern) else { return board }
        for (i, cell) in grid.enumerated() where cell.count == 1 {
            let v = cell.first ?? 0
            board.place(i, tool: v == 0 ? .cross : .thread(v))
        }
        return board
    }
}
