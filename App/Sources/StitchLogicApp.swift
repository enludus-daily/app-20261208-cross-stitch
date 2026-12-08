import SwiftUI
import UIKit

@main
struct StitchLogicApp: App {
    private let model = Launch.shared

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
        }
    }
}

struct RootView: View {
    let model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        @Bindable var model = model
        ZStack {
            LinenBackground().equatable().ignoresSafeArea()
            if !model.onboarded {
                OnboardingView().transition(.opacity)
            } else if model.screen == .play {
                PlayView().transition(.opacity)
            } else {
                HomeView().transition(.opacity)
            }
        }
        // シートが出ている間は、下の画面を読み上げ・UI テストの対象から外す
        .accessibilityHidden(model.activeSheet != nil)
        .animation(Launch.isFreshUITest ? nil : .easeOut(duration: 0.25), value: model.screen)
        .animation(Launch.isFreshUITest ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: model.banner)
        .transaction { t in
            if Launch.isFreshUITest {
                t.disablesAnimations = true
                t.animation = nil
            }
        }
        .environment(model)
        // 布と木を自前で描くので、ライトに固定する
        .preferredColorScheme(.light)
        .sheet(item: $model.activeSheet, onDismiss: {
            if model.summary?.won == true, model.activeSheet == nil, model.screen == .play { model.resultClosed() }
        }) { sheet in
            SheetContent(sheet: sheet)
                .environment(model)
                .environment(\.locale, Lang.locale)
                .presentationCornerRadius(Theme.radiusL)
                .presentationDetents([.large])
                .preferredColorScheme(.light)
        }
        // 手応えの表（README）：糸を選ぶ・縫う・縫わない・列がそろう・まちがい・仕上がり・ほどける・糸通し
        .sensoryFeedback(trigger: model.pickTick) { _, _ in model.hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: model.stitchTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.45) : nil }
        .sensoryFeedback(trigger: model.crossTick) { _, _ in model.hapticsOn ? .impact(flexibility: .rigid, intensity: 0.25) : nil }
        .sensoryFeedback(trigger: model.lineTick) { _, _ in model.hapticsOn ? .impact(weight: .medium, intensity: 0.8) : nil }
        .sensoryFeedback(trigger: model.mistakeTick) { _, _ in model.hapticsOn ? .error : nil }
        .sensoryFeedback(trigger: model.winTick) { _, _ in model.hapticsOn ? .success : nil }
        .sensoryFeedback(trigger: model.loseTick) { _, _ in model.hapticsOn ? .warning : nil }
        .sensoryFeedback(trigger: model.hintTick) { _, _ in model.hapticsOn ? .impact(flexibility: .soft, intensity: 0.7) : nil }
        .modifier(WideOverride(on: Launch.scene == "wide" || Launch.scene == "widehome"))
        .task { await Launch.run(model) }
        .task { await model.purchases.load() }
        .onAppear { model.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, v in model.reduceMotion = v }
        .onChange(of: scenePhase) { _, phase in
            guard !model.still, !Launch.isDemo, !Launch.isFreshUITest else { return }
            if phase == .active { model.refreshDay() }
            if phase == .background { model.storeProgress(); model.flushSave() }
        }
        .environment(\.locale, Lang.locale)
    }
}

/// 撮影の場面 wide だけ、広い画面の並べ方（size class regular）を強制する（Duo の内側は CI で描かれないため）
struct WideOverride: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if on {
            GeometryReader { geo in
                let target: CGFloat = 900
                let scale = geo.size.width / target
                content
                    .environment(\.horizontalSizeClass, .regular)
                    .frame(width: target, height: geo.size.height / scale)
                    .scaleEffect(scale, anchor: .topLeading)
            }
            .background(LinenBackground().equatable().ignoresSafeArea())
        } else {
            content
        }
    }
}

/// 起動の仕方：ふつう・撮影（-screenshotScene <名前>）・デモ（-demo）・UI テスト（-uiTestFresh）。
/// 撮影とデモは見本のデータで動かし、保存されたデータを書き換えない
@MainActor
enum Launch {
    /// 撮る画面の名前。後ろに _ja を付けると日本語で撮る（CI のシミュレータは英語のため）
    static var scene: String? {
        var value = UserDefaults.standard.string(forKey: "screenshotScene") ?? ""
        if value.hasSuffix("_ja") { value = String(value.dropLast(3)) }
        return value.isEmpty || value == "launch" ? nil : value
    }

    static var forcesJapanese: Bool {
        UserDefaults.standard.string(forKey: "screenshotScene")?.hasSuffix("_ja") ?? false
    }

    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-demo") }
    static var isFreshUITest: Bool { ProcessInfo.processInfo.arguments.contains("-uiTestFresh") }

    static let shared: AppModel = makeModel()

    /// 撮影の日（決まった日にして、毎回同じ図案になるように）
    static func stageDate() -> Date {
        Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 15, minute: 0)) ?? Date()
    }

    static func makeModel() -> AppModel {
        Lang.forcedJapanese = forcesJapanese
        if isFreshUITest {
            // シートの出入りの動きを止める（閉じかけのシートの下で、主なボタンが「押せない」と判定されないように）
            UIView.setAnimationsEnabled(false)
            let model = AppModel(persists: false, now: stageDate())
            model.onboarded = false
            model.still = true
            model.soundOn = false
            return model
        }
        guard isDemo || scene != nil else { return AppModel() }
        let model = AppModel(persists: false, now: stageDate())
        model.still = scene != nil
        model.freezeBanner = scene != nil
        model.soundOn = isDemo
        let name = scene ?? ""
        model.onboarded = !name.hasPrefix("onboarding")
        model.onboardingPage = name == "onboarding2" ? 1 : (name == "onboarding3" ? 2 : 0)
        if name != "empty" && !name.hasPrefix("onboarding") {
            model.save = sampleSave(model)
        }
        return model
    }

    /// 見本：遊んで 10 日目くらい。過ぎた 9 日のうち 8 日を仕上げ、図案集も 9 枚
    static func sampleSave(_ model: AppModel) -> SaveData {
        var s = SaveData()
        for back in 1...9 where back != 5 {
            let d = Days.offset(model.now, days: -back, calendar: model.calendar)
            let p = Daily.pattern(for: d, calendar: model.calendar)
            s.record(pattern: p, mistakes: back % 3 == 0 ? 1 : 0, day: Days.key(d, calendar: model.calendar))
        }
        for p in Catalog.pool(.small).prefix(9) {
            s.record(pattern: p, mistakes: 0, day: nil)
        }
        return s
    }

    /// 正しい印を、上の行から割合ぶん置く（撮影の途中の盤）
    static func partial(_ pattern: Pattern, fraction: Double, skipEvery: Int = 0) -> Board {
        var b = Board(pattern: pattern)
        let n = Int(Double(pattern.cellCount) * fraction)
        for i in 0..<n {
            if skipEvery > 0, i % skipEvery == 0, pattern.cells[i] == 0 { continue }
            let v = pattern.cells[i]
            b.place(i, tool: v == 0 ? .cross : .thread(v))
        }
        b.crossFinishedLines()
        return b
    }

    static func run(_ model: AppModel) async {
        if isDemo {
            await Demo.play(model)
            return
        }
        guard let scene else { return }
        if scene.hasPrefix("onboarding") { return }
        let today = model.todayPattern
        switch scene {
        case "home", "widehome":
            model.save.progress["daily:" + model.today] = SavedBoard(marks: partial(today, fraction: 0.45).marks.map(\.code), mistakes: 0, hints: 0)
        case "play", "wide":
            model.open(today, day: model.today)
            model.board = partial(today, fraction: 0.45, skipEvery: 3)
            model.tool = .thread(1)
        case "big", "zoom":
            if let p = Catalog.pattern("fox") {
                model.forcePro = true
                model.open(p, day: nil)
                model.board = partial(p, fraction: 0.5, skipEvery: 4)
                if scene == "zoom" { model.setZoom(1.8); model.pan = CGSize(width: 60, height: -40) }
            }
        case "mistake":
            model.open(today, day: model.today)
            var b = partial(today, fraction: 0.3)
            if let i = today.cells.indices.first(where: { b.marks[$0] == .none && today.cells[$0] == 0 }) {
                b.place(i, tool: .thread(1))
                model.mistakeCell = i
            }
            model.board = b
            model.showBanner(trf("まちがい：糸が 1 本ほつれた（のこり %d 本）", "Wrong stitch — a thread frayed (%d left)", b.threadsLeft))
        case "result":
            model.open(today, day: model.today)
            var b = partial(today, fraction: 1)
            b.finish()
            model.board = b
            model.save.record(pattern: today, mistakes: 0, day: model.today)
            model.summary = Summary(pattern: today, won: true, mistakes: 0, day: model.today, streak: model.streak, firstTime: true)
            model.activeSheet = .result
        case "lost":
            model.open(today, day: model.today)
            var b = partial(today, fraction: 0.4)
            for i in today.cells.indices where b.marks[i] == .none && today.cells[i] == 0 && !b.isLost {
                b.place(i, tool: .thread(1))
            }
            model.board = b
            model.summary = Summary(pattern: today, won: false, mistakes: b.mistakes, day: model.today, streak: model.streak, firstTime: false)
            model.activeSheet = .result
        case "collection": model.activeSheet = .collection
        case "wall": model.activeSheet = .wall
        case "settings": model.activeSheet = .settings
        case "paywall": model.activeSheet = .paywall
        case "howto": model.activeSheet = .howto
        default: break
        }
    }
}

/// デモの再生（YouTube の録画用。人の操作なしで約 18 秒）
/// 机の上の今日の図案 → 糸を選んで、数字のとおり列をなぞって縫う → まちがいで糸がほつれる → 仕上がって枠が持ち上がる
@MainActor
enum Demo {
    static func play(_ model: AppModel) async {
        func wait(_ s: Double) async { try? await Task.sleep(for: .milliseconds(Int(s * 1000))) }
        model.onboarded = true
        await wait(2.4)
        let p = model.todayPattern
        model.open(p, day: model.today)
        await wait(1.2)
        let size = p.size
        // 行ごとに、色の塊をなぞる
        for r in 0..<size {
            var c = 0
            while c < size {
                let v = p.cells[r * size + c]
                var end = c
                while end + 1 < size && p.cells[r * size + end + 1] == v { end += 1 }
                if v > 0 {
                    if model.tool != .thread(v) { model.select(.thread(v)); await wait(0.12) }
                    model.beginStroke(at: r * size + c)
                    if end > c { model.continueStroke(row: r, col: end) }
                    model.endStroke()
                    await wait(0.2)
                }
                c = end + 1
            }
            if r == 4, let i = (0..<p.cellCount).first(where: { model.board?.marks[$0] == Mark.none && p.cells[$0] == 0 && $0 / size > 5 }) {
                // まちがいを 1 回見せる
                model.select(.thread(1))
                model.beginStroke(at: i)
                model.endStroke()
                await wait(0.9)
            }
            if model.board?.isComplete == true { break }
            await wait(0.1)
        }
    }
}
