import Foundation
import Testing
@testable import StitchLogic

struct PatternTests {
    @Test func catalogHasSixtyOneUniquePatterns() {
        #expect(Catalog.all.count == 61)
        #expect(Set(Catalog.all.map(\.id)).count == Catalog.all.count)
        #expect(Catalog.pool(.small).count == 44)
        #expect(Catalog.pool(.medium).count == 12)
        #expect(Catalog.pool(.large).count == 5)
    }

    @Test func everyPatternIsSquareAndUsesItsThreads() {
        for p in Catalog.all {
            #expect(p.cells.count == p.size * p.size, "\(p.id)")
            let used = Set(p.cells.filter { $0 > 0 })
            #expect(used == Set(1...p.threads.count), "\(p.id) の糸の色")
        }
    }

    /// うれしい：どの図案も、行と列の推理だけで解ける（勘で置く場面がない。解もひとつ）
    @Test func everyPatternSolvesByLogicAlone() {
        for p in Catalog.all {
            #expect(Solver.solvesByLogic(p), "\(p.id) が推理だけで解けない")
        }
    }

    @Test func cluesCountRunsAndSplitColors() {
        #expect(Pattern.clues([0, 1, 1, 0, 1, 2, 2, 0]) == [Clue(color: 1, length: 2), Clue(color: 1, length: 1), Clue(color: 2, length: 2)])
        #expect(Pattern.clues([0, 0, 0]).isEmpty)
    }

    @Test func lineSolverFindsOverlap() {
        // 長さ 5 の列に 4 の塊：真ん中の 3 つは必ず縫う
        let all: Set<Int> = [0, 1]
        let res = Solver.line([Clue(color: 1, length: 4)], Array(repeating: all, count: 5))
        #expect(res?[1] == [1] && res?[2] == [1] && res?[3] == [1])
        #expect(res?[0] == all)
    }

    @Test func sameColorRunsNeedAGapDifferentColorsDoNot() {
        let all: Set<Int> = [0, 1, 2]
        // 3 マスに 1・1（同じ色）なら 1 . 1 に決まる
        let same = Solver.line([Clue(color: 1, length: 1), Clue(color: 1, length: 1)], Array(repeating: all, count: 3))
        #expect(same == [[1], [0], [1]])
        // ちがう色ならくっついてよい（決まらない）
        let diff = Solver.line([Clue(color: 1, length: 1), Clue(color: 2, length: 1)], Array(repeating: all, count: 3))
        #expect(diff?[1] == [0, 1, 2])
    }
}

struct BoardTests {
    let heart = Catalog.pattern("heart")!

    @Test func rightStitchIsPlacedWrongOneFraysAThread() {
        var b = Board(pattern: heart)
        let stitch = heart.cells.firstIndex { $0 > 0 }!
        let empty = heart.cells.firstIndex { $0 == 0 }!
        #expect(b.place(stitch, tool: .thread(heart.cells[stitch])) == .placed)
        #expect(b.place(stitch, tool: .cross) == .ignored)
        #expect(b.place(empty, tool: .thread(1)) == .mistake)
        #expect(b.mistakes == 1)
        #expect(b.marks[empty] == .cross)
        #expect(b.threadsLeft == 2)
    }

    @Test func crossOnAStitchRevealsTheMendedStitch() {
        var b = Board(pattern: heart)
        let stitch = heart.cells.firstIndex { $0 > 0 }!
        #expect(b.place(stitch, tool: .cross) == .mistake)
        #expect(b.marks[stitch] == .stitch(heart.cells[stitch], mended: true))
    }

    @Test func threeMistakesUnravel() {
        var b = Board(pattern: heart)
        let empties = heart.cells.indices.filter { heart.cells[$0] == 0 }
        for i in empties.prefix(3) { b.place(i, tool: .thread(1)) }
        #expect(b.isLost)
        #expect(b.place(empties[3], tool: .cross) == .ignored)
        b.reset()
        #expect(!b.isLost && !b.isStarted)
    }

    @Test func logicalPlayerFinishesEveryPatternWithoutMistakes() {
        for p in Catalog.all {
            let b = AutoPlayer.logical(p)
            #expect(b.isComplete, "\(p.id)")
            #expect(b.mistakes == 0, "\(p.id)")
        }
    }

    /// 惜しい：推理を使わずに置く操作は、9 割以上で 3 回まちがえてほどける
    @Test func guessingUnravelsNineTimesOutOfTen() {
        var lost = 0
        let trials = 200
        for t in 0..<trials {
            let p = Daily.pattern(forIndex: t)
            if AutoPlayer.random(p, seed: UInt64(t) &* 977 &+ 13).isLost { lost += 1 }
        }
        #expect(Double(lost) / Double(trials) >= 0.9)
    }

    @Test func finishedLinesGetSkipMarks() {
        var b = Board(pattern: heart)
        // 1 行目（全部空き）は何も縫わなくてもそろっている
        let placed = b.crossFinishedLines()
        #expect(placed.contains(0))
        #expect(b.marks[0] == .cross)
    }

    @Test func hintStitchesOnlyCertainCellsThreeTimes() {
        for id in ["heart", "lighthouse", "fox"] {
            var b = Board(pattern: Catalog.pattern(id)!)
            for _ in 0..<3 {
                let cells = b.useHint()
                #expect(!cells.isEmpty, "\(id)")
                for i in cells { #expect(b.pattern.cells[i] > 0) }
            }
            #expect(b.hintsLeft == 0)
            #expect(b.useHint().isEmpty)
            #expect(b.mistakes == 0)
        }
    }

    @Test func undoKeepsMendedStitchesAndMistakes() {
        var b = Board(pattern: heart)
        let s = heart.cells.indices.filter { heart.cells[$0] > 0 }
        b.place(s[0], tool: .thread(heart.cells[s[0]]))
        b.place(s[1], tool: .cross) // まちがい → 直した縫い目
        b.undo([s[0], s[1]])
        #expect(b.marks[s[0]] == .none)
        #expect(b.marks[s[1]] != .none)
        #expect(b.mistakes == 1)
    }

    @Test func markCodesRoundTrip() {
        for m in [Mark.none, .cross, .stitch(3, mended: false), .stitch(2, mended: true)] {
            #expect(Mark(code: m.code) == m)
        }
    }
}

struct DailyTests {
    /// 怖い：1 週間に やさしい・ふつう・むずかしい がそろい、むずかしい日は 20×20
    @Test func everyWeekHasAllThreeTiers() {
        for week in 0..<10 {
            let tiers = Set((0..<7).map { Daily.pattern(forIndex: week * 7 + $0).tier })
            #expect(tiers == Set(Tier.allCases))
        }
        #expect(Daily.pattern(forIndex: 6).size == 20)
    }

    @Test func dailyIsTheSameForEveryoneAndChangesDayToDay() {
        for d in 0..<60 {
            #expect(Daily.pattern(forIndex: d) == Daily.pattern(forIndex: d))
            #expect(Daily.pattern(forIndex: d).id != Daily.pattern(forIndex: d + 1).id)
        }
        let month = Set((0..<30).map { Daily.pattern(forIndex: $0).id })
        #expect(month.count >= 18)
    }

    @Test func bigPatternsTakeLonger() {
        func avg(_ t: Tier) -> Double {
            let pool = Catalog.pool(t)
            return Double(pool.map(\.stitchCount).reduce(0, +)) / Double(pool.count)
        }
        #expect(avg(.large) > avg(.medium) * 1.5)
        #expect(avg(.medium) > avg(.small) * 1.5)
    }

    @Test func dayIndexCountsFromDecemberFirst() {
        let cal = Calendar(identifier: .gregorian)
        let d = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 22))!
        #expect(Daily.dayIndex(d, calendar: cal) == 7)
    }
}

struct SaveTests {
    let cal = Calendar(identifier: .gregorian)

    @Test func streakCountsBackFromTodayOrYesterday() {
        var s = SaveData()
        let today = cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 12))!
        let heart = Catalog.pattern("heart")!
        for back in 1...3 {
            s.record(pattern: heart, mistakes: 0, day: Days.key(Days.offset(today, days: -back, calendar: cal), calendar: cal))
        }
        #expect(s.streak(today: today, calendar: cal) == 3)
        s.record(pattern: heart, mistakes: 2, day: Days.key(today, calendar: cal))
        #expect(s.streak(today: today, calendar: cal) == 4)
        #expect(s.finished["heart"] == 0)
        #expect(s.wallCount(month: today, calendar: cal) == 4)
    }

    @Test func freeAndTrialPatterns() {
        #expect(Catalog.freeIDs.count == 20)
        #expect(!Catalog.freeIDs.contains(Catalog.trialID))
        #expect(Catalog.pattern(Catalog.trialID) != nil)
        #expect(Catalog.all.filter(\.seasonal).allSatisfy { !Catalog.freeIDs.contains($0.id) })
    }
}
