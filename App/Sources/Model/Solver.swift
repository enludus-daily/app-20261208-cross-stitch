import Foundation

/// 色つきのお絵かきロジックの解き手（行と列の推理だけ）。scripts/patterns/solver.py と同じ決まり。
/// 各マスにあり得る値（0＝縫わない、1...＝色）の集合を、列ごとの「あり得る置き方の全部」で絞る。
enum Solver {
    typealias Cell = Set<Int>

    /// 1 列を推理する。矛盾なら nil
    static func line(_ clues: [Clue], _ possible: [Cell]) -> [Cell]? {
        let n = possible.count
        let k = clues.count
        func fits(_ i: Int, _ j: Int) -> Int? {
            let c = clues[j].color, l = clues[j].length
            if i + l > n { return nil }
            for x in i..<(i + l) where !possible[x].contains(c) { return nil }
            let end = i + l
            if j + 1 < k, clues[j + 1].color == c {
                if end >= n || !possible[end].contains(0) { return nil }
                return end + 1
            }
            return end
        }
        var reach = Array(repeating: Array(repeating: false, count: k + 1), count: n + 2)
        reach[n][k] = true
        for i in stride(from: n, through: 0, by: -1) {
            for j in stride(from: k, through: 0, by: -1) {
                if i == n && j == k { continue }
                var ok = false
                if i < n, possible[i].contains(0), reach[i + 1][j] { ok = true }
                if !ok, j < k, let next = fits(i, j), reach[next][j + 1] { ok = true }
                reach[i][j] = ok
            }
        }
        guard reach[0][0] else { return nil }
        var seen = Array(repeating: Array(repeating: false, count: k + 1), count: n + 2)
        seen[0][0] = true
        var out = Array(repeating: Cell(), count: n)
        for i in 0...n {
            for j in 0...k where seen[i][j] && reach[i][j] {
                if i < n, possible[i].contains(0), reach[i + 1][j] {
                    out[i].insert(0)
                    seen[i + 1][j] = true
                }
                if j < k, let next = fits(i, j), reach[next][j + 1] {
                    let c = clues[j].color, l = clues[j].length
                    for x in i..<(i + l) { out[x].insert(c) }
                    if next > i + l { out[i + l].insert(0) }
                    seen[next][j + 1] = true
                }
            }
        }
        return out
    }

    /// いまの盤（決まったマスは 1 つの値）から、推理で決まるところまで絞る
    static func deduce(_ pattern: Pattern, start: [Cell]? = nil) -> [Cell]? {
        let size = pattern.size
        let all = Set([0] + Array(1...max(1, pattern.threads.count)))
        var grid = start ?? Array(repeating: all, count: size * size)
        var changed = true
        while changed {
            changed = false
            for r in 0..<size {
                let row = (0..<size).map { grid[r * size + $0] }
                guard let res = line(pattern.rowClues[r], row) else { return nil }
                for c in 0..<size where res[c] != grid[r * size + c] {
                    grid[r * size + c] = res[c]
                    changed = true
                }
            }
            for c in 0..<size {
                let col = (0..<size).map { grid[$0 * size + c] }
                guard let res = line(pattern.colClues[c], col) else { return nil }
                for r in 0..<size where res[r] != grid[r * size + c] {
                    grid[r * size + c] = res[r]
                    changed = true
                }
            }
        }
        return grid
    }

    /// 推理だけで全部のマスが決まるか（決まれば解もひとつ）
    static func solvesByLogic(_ pattern: Pattern) -> Bool {
        guard let grid = deduce(pattern) else { return false }
        return grid.enumerated().allSatisfy { i, cell in cell == [pattern.cells[i]] }
    }

    /// いまの印から、推理で決まり、まだ印のないマスを 1 列ぶん返す（ヒント）
    static func hint(_ pattern: Pattern, marks: [Mark]) -> [Int] {
        let all = Set([0] + Array(1...max(1, pattern.threads.count)))
        let start: [Cell] = marks.map { m in
            switch m {
            case .none: all
            case .cross: [0]
            case .stitch(let c, _): [c]
            }
        }
        let size = pattern.size
        // 1 列だけ推理して、いちばん多く決まる列を選ぶ（その列だけ教える）
        var best: [Int] = []
        for isRow in [true, false] {
            for a in 0..<size {
                let idx = (0..<size).map { isRow ? a * size + $0 : $0 * size + a }
                let clues = isRow ? pattern.rowClues[a] : pattern.colClues[a]
                guard let res = line(clues, idx.map { start[$0] }) else { continue }
                let found = idx.enumerated().filter { k, i in res[k].count == 1 && marks[i] == .none && pattern.cells[i] > 0 }.map { $0.1 }
                if found.count > best.count { best = found }
            }
        }
        if !best.isEmpty { return best }
        // 1 列で決まらないときは、全体の推理で決まる縫い目を 1 つ
        if let grid = deduce(pattern, start: start),
           let i = grid.indices.first(where: { grid[$0].count == 1 && marks[$0] == .none && pattern.cells[$0] > 0 }) {
            return [i]
        }
        return pattern.cells.indices.first(where: { marks[$0] == .none && pattern.cells[$0] > 0 }).map { [$0] } ?? []
    }
}
