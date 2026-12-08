import Foundation
import Observation
import SwiftUI

enum Screen: Hashable { case home, play }

enum SheetKind: String, Identifiable {
    case result, collection, wall, settings, paywall, howto
    var id: String { rawValue }
}

/// 刺繍枠の形（丸は無料、ほかは Pro）
enum HoopStyle: String, CaseIterable, Identifiable, Sendable {
    case round, oval, square, brass
    var id: String { rawValue }
    var name: String {
        switch self {
        case .round: tr("ぶなの丸枠", "Beech hoop")
        case .oval: tr("くるみの楕円", "Walnut oval")
        case .square: tr("白木の角枠", "Ash frame")
        case .brass: tr("真鍮の丸枠", "Brass hoop")
        }
    }
    var isPro: Bool { self != .round }
}

/// 仕上がりのシートに出すもの
struct Summary: Equatable {
    var pattern: Pattern
    var won: Bool
    var mistakes: Int
    var day: String?
    var streak: Int
    var firstTime: Bool
}

@MainActor
@Observable
final class AppModel {
    // MARK: 保存
    let persists: Bool
    var save: SaveData
    var onboarded: Bool { didSet { if persists { UserDefaults.standard.set(onboarded, forKey: "onboarded") } } }
    var soundOn: Bool { didSet { if persists { UserDefaults.standard.set(soundOn, forKey: "soundOn") } } }
    var hapticsOn: Bool { didSet { if persists { UserDefaults.standard.set(hapticsOn, forKey: "hapticsOn") } } }
    var hoop: HoopStyle { didSet { if persists { UserDefaults.standard.set(hoop.rawValue, forKey: "hoop") } } }
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    // MARK: 画面
    var screen: Screen = .home
    var activeSheet: SheetKind?
    var onboardingPage = 0
    var now: Date
    let calendar = Calendar.current
    /// 撮影・UI テスト（動きを止める）
    var still = false
    var reduceMotion = false
    var banner: String?
    var freezeBanner = false
    @ObservationIgnored private var bannerTask: Task<Void, Never>?

    // MARK: 課金
    let purchases: PurchaseStore
    var forcePro = false
    var isPro: Bool { forcePro || purchases.entitlements.isPro }
    static let bundleID = Bundle.main.bundleIdentifier ?? "com.enludus.daily.031"
    static let proID = ProductID.pro(bundleID: bundleID)
    /// 無料で縫える過去の毎日の図案（きのうだけ）。Pro は 30 日
    static let freePastDays = 1
    static let proPastDays = 30

    // MARK: 盤
    var board: Board?
    /// 毎日の図案なら日付
    var boardDay: String?
    var tool: Tool = .thread(1)
    var zoom: CGFloat = 1
    var pan: CGSize = .zero
    var moving = false
    var summary: Summary?
    /// 直前のひと筆（戻す用）
    var lastStroke: [Int] = []
    @ObservationIgnored private var stroke: (start: Int, axis: Int?, cells: [Int], broken: Bool)?
    /// 縫い目が入った時刻（ふくらむ動き）
    var recent: [Int: Date] = [:]
    /// ほどけた目・まちがえた目（赤くふるえる）
    var mistakeCell: Int?
    var shakeTick = 0

    // MARK: 手応え（振動・音のきっかけ）
    var stitchTick = 0
    var crossTick = 0
    var lineTick = 0
    var mistakeTick = 0
    var winTick = 0
    var loseTick = 0
    var hintTick = 0
    var pickTick = 0

    init(persists: Bool = true, now: Date = Date()) {
        self.persists = persists
        self.now = now
        let d = UserDefaults.standard
        if persists {
            save = SaveData.load()
            onboarded = d.bool(forKey: "onboarded")
            soundOn = d.object(forKey: "soundOn") as? Bool ?? true
            hapticsOn = d.object(forKey: "hapticsOn") as? Bool ?? true
            hoop = HoopStyle(rawValue: d.string(forKey: "hoop") ?? "") ?? .round
        } else {
            save = SaveData()
            onboarded = true
            soundOn = true
            hapticsOn = true
            hoop = .round
        }
        let ids = [AppModel.proID]
        purchases = PurchaseStore(productIDs: ids, proProductIDs: Set(ids))
    }

    // MARK: 日付
    var today: String { Days.key(now, calendar: calendar) }
    var todayPattern: Pattern { Daily.pattern(for: now, calendar: calendar) }
    var todayDone: Bool { save.daily[today] != nil }
    var streak: Int { save.streak(today: now, calendar: calendar) }

    func refreshDay() { now = Date() }

    /// 過去の毎日の図案（新しい順）。back=1 がきのう
    func pastDays(_ count: Int) -> [(date: Date, key: String, pattern: Pattern)] {
        (1...count).map { back in
            let d = Days.offset(now, days: -back, calendar: calendar)
            return (d, Days.key(d, calendar: calendar), Daily.pattern(for: d, calendar: calendar))
        }
    }

    // MARK: 図案を開く
    func canOpen(_ pattern: Pattern) -> Bool {
        isPro || Catalog.freeIDs.contains(pattern.id) || (pattern.id == Catalog.trialID && (!save.trialUsed || save.progress[pattern.id] != nil))
    }

    func canOpenDay(back: Int) -> Bool { back == 0 || back <= AppModel.freePastDays || isPro }

    func openToday() { open(todayPattern, day: today) }

    func open(_ pattern: Pattern, day: String?) {
        let key = progressKey(pattern, day: day)
        if let p = save.progress[key] {
            board = Board(pattern: pattern, marks: p.marks.map(Mark.init(code:)), mistakes: p.mistakes, hintsUsed: p.hints)
            if board?.isLost == true { board?.reset() }
        } else {
            board = Board(pattern: pattern)
        }
        if pattern.id == Catalog.trialID, !isPro, !Catalog.freeIDs.contains(pattern.id) {
            save.trialUsed = true
        }
        boardDay = day
        tool = .thread(1)
        zoom = 1
        pan = .zero
        moving = false
        lastStroke = []
        recent = [:]
        mistakeCell = nil
        summary = nil
        activeSheet = nil
        screen = .play
    }

    func progressKey(_ pattern: Pattern, day: String?) -> String {
        if let day { return "daily:" + day }
        return pattern.id
    }

    func quit() {
        storeProgress()
        flushSave()
        board = nil
        screen = .home
    }

    // MARK: 縫う
    func select(_ t: Tool) {
        tool = t
        moving = false
        pickTick += 1
        Sound.play(.pick, on: soundOn)
    }

    var boardStrokeIdle: Bool { stroke == nil }

    func beginStroke(at i: Int) {
        guard let board, !board.isOver else { return }
        stroke = (i, nil, [], false)
        applyStroke(to: [i])
    }

    func continueStroke(row: Int, col: Int) {
        guard var s = stroke, let board else { return }
        let size = board.size
        let r0 = s.start / size, c0 = s.start % size
        if s.axis == nil {
            if row != r0 { s.axis = 1 } else if col != c0 { s.axis = 0 }
        }
        stroke = s
        guard let axis = s.axis else { return }
        var cells: [Int] = []
        if axis == 0 {
            let lo = min(c0, col), hi = max(c0, col)
            let order = col >= c0 ? Array(lo...hi) : Array((lo...hi).reversed())
            cells = order.map { r0 * size + $0 }
        } else {
            let lo = min(r0, row), hi = max(r0, row)
            let order = row >= r0 ? Array(lo...hi) : Array((lo...hi).reversed())
            cells = order.map { $0 * size + c0 }
        }
        applyStroke(to: cells)
    }

    func endStroke() {
        if let s = stroke, !s.cells.isEmpty { lastStroke = s.cells }
        stroke = nil
        storeProgress()
        scheduleSave()
    }

    private func applyStroke(to cells: [Int]) {
        guard var s = stroke, var b = board, !s.broken else { return }
        var placedStitch = false, placedCross = false
        for i in cells where b.marks[i] == .none {
            let result = b.place(i, tool: tool)
            switch result {
            case .placed:
                s.cells.append(i)
                if case .thread(_) = tool { placedStitch = true; recent[i] = Date() } else { placedCross = true }
            case .mistake:
                s.broken = true
                mistakeCell = i
                recent[i] = Date()
                mistakeTick += 1
                shakeTick += 1
                Sound.play(.snap, on: soundOn)
                if b.isLost {
                    showBanner(tr("糸がほどけてしまった", "The thread came undone"))
                } else {
                    showBanner(trf("まちがい：糸が 1 本ほつれた（のこり %d 本）", "Wrong stitch — a thread frayed (%d left)", b.threadsLeft))
                }
            case .ignored:
                break
            }
            if s.broken { break }
        }
        stroke = s
        let auto = b.crossFinishedLines()
        if placedStitch { stitchTick += 1; Sound.play(.stitch, on: soundOn) } else if placedCross { crossTick += 1; Sound.play(.cross, on: soundOn) }
        if !auto.isEmpty && !b.isComplete {
            lineTick += 1
            Sound.play(.line, on: soundOn)
        }
        board = b
        checkEnd()
    }

    func useHint() {
        guard var b = board else { return }
        let cells = b.useHint()
        guard !cells.isEmpty else { return }
        for i in cells { recent[i] = Date() }
        b.crossFinishedLines()
        board = b
        lastStroke = []
        hintTick += 1
        Sound.play(.hint, on: soundOn)
        showBanner(trf("糸通し：この列はここが縫える（のこり %d 回）", "Threader: these stitches are certain (%d left)", b.hintsLeft))
        storeProgress()
        scheduleSave()
        checkEnd()
    }

    func undo() {
        guard var b = board, !lastStroke.isEmpty else { return }
        b.undo(lastStroke)
        board = b
        lastStroke = []
        Sound.play(.cross, on: soundOn)
        storeProgress()
        scheduleSave()
    }

    func restart() {
        guard var b = board else { return }
        b.reset()
        board = b
        lastStroke = []
        recent = [:]
        summary = nil
        activeSheet = nil
        storeProgress()
        scheduleSave()
    }

    func setZoom(_ z: CGFloat) {
        zoom = min(2.4, max(1, z))
        if zoom <= 1.01 { pan = .zero; moving = false }
    }

    private func checkEnd() {
        guard var b = board else { return }
        if b.isComplete {
            b.finish()
            board = b
            let firstTime = save.finished[b.pattern.id] == nil
            save.record(pattern: b.pattern, mistakes: b.mistakes, day: boardDay)
            save.progress[progressKey(b.pattern, day: boardDay)] = nil
            summary = Summary(pattern: b.pattern, won: true, mistakes: b.mistakes, day: boardDay, streak: streak, firstTime: firstTime)
            winTick += 1
            Sound.play(.win, on: soundOn)
            flushSave()
            presentResult(after: still ? 0 : 1.1)
        } else if b.isLost {
            summary = Summary(pattern: b.pattern, won: false, mistakes: b.mistakes, day: boardDay, streak: streak, firstTime: false)
            loseTick += 1
            Sound.play(.lose, on: soundOn)
            save.progress[progressKey(b.pattern, day: boardDay)] = nil
            flushSave()
            presentResult(after: still ? 0 : 0.9)
        }
    }

    private func presentResult(after seconds: Double) {
        if seconds <= 0 { activeSheet = .result; return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(Int(seconds * 1000)))
            guard let self else { return }
            if self.summary != nil, self.screen == .play { self.activeSheet = .result }
        }
    }

    /// 仕上がりのシートを閉じた
    func resultClosed() {
        guard let s = summary else { return }
        if s.won {
            board = nil
            screen = .home
            summary = nil
        }
    }

    // MARK: 保存
    func storeProgress() {
        guard let b = board, !b.isOver else { return }
        let key = progressKey(b.pattern, day: boardDay)
        if b.isStarted {
            save.progress[key] = SavedBoard(marks: b.marks.map(\.code), mistakes: b.mistakes, hints: b.hintsUsed)
        } else {
            save.progress[key] = nil
        }
    }

    /// 1 手ごとに書かず、手が止まってからまとめて書く
    func scheduleSave() {
        guard persists else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            self?.save.store()
        }
    }

    func flushSave() {
        guard persists else { return }
        saveTask?.cancel()
        save.store()
    }

    // MARK: 一言
    func showBanner(_ text: String) {
        banner = text
        bannerTask?.cancel()
        guard !freezeBanner else { return }
        bannerTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(2200))
            guard !Task.isCancelled else { return }
            self?.banner = nil
        }
    }
}
