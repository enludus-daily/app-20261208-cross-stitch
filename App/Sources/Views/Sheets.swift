import StoreKit
import SwiftUI

struct SheetContent: View {
    let sheet: SheetKind
    var body: some View {
        ZStack {
            LinenBackground().equatable().ignoresSafeArea()
            switch sheet {
            case .result: ResultSheet()
            case .collection: CollectionSheet()
            case .wall: WallSheet()
            case .settings: SettingsSheet()
            case .paywall: PaywallSheet()
            case .howto: HowToSheet()
            }
        }
    }
}

/// シートの上の見出しと閉じるボタン
struct SheetHeader: View {
    @Environment(AppModel.self) private var model
    let title: String
    var body: some View {
        HStack {
            Text(title).font(Theme.title(22)).foregroundStyle(Theme.ink)
            Spacer()
            Button {
                model.activeSheet = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.swatch))
            }
            .accessibilityLabel(tr("閉じる", "Close"))
            .accessibilityIdentifier("main.close")
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 6)
    }
}

// MARK: - 仕上がり

struct ResultSheet: View {
    @Environment(AppModel.self) private var model
    @State private var lifted = false

    var body: some View {
        if let s = model.summary {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 16) {
                        Text(s.won ? tr("仕上がり", "Finished!") : tr("糸がほどけてしまった", "The thread came undone"))
                            .font(Theme.title(30))
                            .foregroundStyle(s.won ? Theme.ink : Theme.mistake)
                            .padding(.top, 28)
                        HoopView(style: model.hoop, lineWidth: 14) {
                            if s.won {
                                EmbroideryView(pattern: s.pattern)
                            } else if let b = model.board {
                                EmbroideryView(pattern: s.pattern, marks: b.marks)
                                    .opacity(0.55)
                            }
                        }
                        .frame(maxWidth: 280)
                        .padding(.top, 18)
                        .rotationEffect(.degrees(lifted ? -2 : 0))
                        .scaleEffect(lifted ? 1 : 0.88)
                        .offset(y: lifted ? -6 : 8)
                        .shadow(color: Theme.walnutDeep.opacity(lifted ? 0.28 : 0.08), radius: lifted ? 14 : 3, y: lifted ? 12 : 2)
                        if s.won {
                            Text(s.pattern.name)
                                .font(Theme.title(24))
                                .foregroundStyle(Theme.ink)
                        }
                        HStack(spacing: 12) {
                            StatTile(value: "\(s.mistakes)", label: tr("まちがい", "Mistakes"), symbol: "scissors")
                            if s.day != nil {
                                StatTile(value: "\(model.streak)", label: tr("続けた日", "Day streak"), symbol: "flame.fill")
                            }
                            StatTile(value: "\(model.save.finished.count)", label: tr("仕上げた図案", "Patterns done"), symbol: "checkmark.seal.fill")
                        }
                        Text(message(s))
                            .font(Theme.label(15))
                            .foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        if s.won, !model.isPro {
                            Button {
                                model.activeSheet = .paywall
                            } label: {
                                Text(trf("Pro なら図案 %d 枚すべてと、過ぎた 30 日の図案", "Pro: all %d patterns and the past 30 days", Catalog.all.count))
                                    .font(Theme.label(14, .semibold))
                                    .underline()
                                    .foregroundStyle(Theme.walnut)
                            }
                            .accessibilityIdentifier("pro.fromResult")
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 12)
                }
                VStack(spacing: 10) {
                    if s.won {
                        Button {
                            model.activeSheet = nil
                            model.resultClosed()
                        } label: {
                            Label(s.day != nil ? tr("壁に飾る", "Hang it on the wall") : tr("図案集にしまう", "Keep it in the book"), systemImage: "pin.fill")
                        }
                        .buttonStyle(StitchButtonStyle())
                        .accessibilityIdentifier("main.hang")
                        ShareLink(item: shareText(s)) {
                            Label(tr("仕上がりを伝える", "Share"), systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SwatchButtonStyle())
                        .accessibilityIdentifier("main.share")
                    } else {
                        Button {
                            model.restart()
                        } label: {
                            Label(tr("はじめから縫い直す", "Start over"), systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(StitchButtonStyle())
                        .accessibilityIdentifier("main.retry")
                        Button {
                            model.activeSheet = nil
                            model.quit()
                        } label: {
                            Text(tr("机にもどる", "Back to the table")).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SwatchButtonStyle())
                        .accessibilityIdentifier("main.leave")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            .onAppear {
                if model.still || model.reduceMotion { lifted = true } else {
                    withAnimation(.spring(response: 0.6, dampingFraction: 0.62).delay(0.15)) { lifted = true }
                }
            }
        }
    }

    private func message(_ s: Summary) -> String {
        if !s.won {
            return tr("3 本の糸がほつれると、刺繍はほどけます。手がかりの数字から、確かな目だけを縫っていこう。", "After three frayed threads the embroidery unravels. Stitch only the cells the clues make certain.")
        }
        if s.mistakes == 0 { return tr("まちがいなし。ひと針も迷わない、きれいな裏側です。", "No mistakes — even the back is neat.") }
        return tr("直した目には小さな結び目が残ります。それも手仕事の味。", "Mended stitches keep a tiny knot. That's the charm of handwork.")
    }

    private func shareText(_ s: Summary) -> String {
        let day = s.day ?? ""
        let knots = String(repeating: "🧵", count: max(0, Board.maxMistakes - s.mistakes))
        return trf("ひと針ロジック %@：%@ を仕上げた %@", "Stitch Logic %@: finished %@ %@", day, s.pattern.name, knots)
    }
}

// MARK: - 図案集

struct CollectionSheet: View {
    @Environment(AppModel.self) private var model
    @State private var tier: Tier = .small

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: tr("図案集", "Pattern book"))
            HStack(spacing: 8) {
                ForEach(Tier.allCases, id: \.self) { t in
                    Button {
                        tier = t
                        Sound.play(.tap, on: model.soundOn)
                    } label: {
                        Text(trf("%@ %d", "%@ %d", t.label, Catalog.pool(t).count))
                            .font(Theme.label(14, .semibold))
                            .foregroundStyle(tier == t ? Theme.cream : Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Capsule().fill(tier == t ? Theme.walnut : Theme.swatch))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("tier.\(t.rawValue)")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 16) {
                    ForEach(Catalog.pool(tier)) { p in
                        cell(p)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                if !model.isPro {
                    Button {
                        model.activeSheet = .paywall
                    } label: {
                        Text(trf("無料は %d 枚。Pro ですべての %d 枚と季節の図案", "%d free patterns. Pro unlocks all %d, seasonal ones too", Catalog.freeIDs.count, Catalog.all.count))
                    }
                    .buttonStyle(SwatchButtonStyle())
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                    .accessibilityIdentifier("pro.fromBook")
                }
            }
        }
    }

    private func number(_ p: Pattern) -> Int { (Catalog.all.firstIndex(of: p) ?? 0) + 1 }

    private func cell(_ p: Pattern) -> some View {
        let done = model.save.finished[p.id] != nil
        let open = model.canOpen(p)
        let started = model.save.progress[p.id] != nil
        return Button {
            if open { model.open(p, day: nil) } else { model.activeSheet = .paywall }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle().fill(Theme.aida)
                    if done {
                        EmbroideryView(pattern: p, holes: false).padding(16)
                    } else if let pr = model.save.progress[p.id] {
                        EmbroideryView(pattern: p, marks: pr.marks.map(Mark.init(code:)), holes: false).padding(16)
                    } else {
                        VStack(spacing: 5) {
                            Text("\(p.size)×\(p.size)").font(Theme.number(13)).foregroundStyle(Theme.inkSoft)
                            HStack(spacing: 3) {
                                ForEach(Array(p.threads.prefix(5).enumerated()), id: \.offset) { _, t in
                                    Circle().fill(t.color).frame(width: 9, height: 9)
                                }
                            }
                        }
                    }
                    Circle().strokeBorder(Theme.beech, lineWidth: 5)
                    if !open {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.cream)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Theme.walnut))
                            .offset(x: 30, y: 30)
                    } else if p.id == Catalog.trialID && !model.isPro {
                        Text(tr("おためし", "Try"))
                            .font(Theme.label(11, .bold))
                            .foregroundStyle(Theme.cream)
                            .padding(.horizontal, 6).padding(.vertical, 3)
                            .background(Capsule().fill(Theme.mistake))
                            .offset(y: 38)
                    }
                }
                .frame(width: 88, height: 88)
                Text(done ? p.name : (started ? tr("縫いかけ", "In progress") : (p.seasonal ? tr("季節の図案", "Seasonal") : trf("No.%d・糸 %d 色", "No.%d · %d colors", number(p), p.threads.count))))
                    .font(Theme.label(12, .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("pattern.\(p.id)")
    }
}

// MARK: - わたしの壁

struct WallSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let cal = model.calendar
        let range = cal.range(of: .day, in: .month, for: model.now) ?? 1..<31
        let comps = cal.dateComponents([.year, .month], from: model.now)
        let first = cal.date(from: comps) ?? model.now
        VStack(spacing: 0) {
            SheetHeader(title: tr("わたしの壁", "My wall"))
            ScrollView {
                VStack(spacing: 16) {
                    Text(first.formatted(.dateTime.year().month(.wide).locale(Lang.locale)))
                        .font(Theme.title(18))
                        .foregroundStyle(Theme.inkSoft)
                    ZStack {
                        // しっくいの壁と木の長押
                        RoundedRectangle(cornerRadius: Theme.radiusM).fill(Color(hex: 0xEFE4D2))
                        VStack(spacing: 0) {
                            Rectangle().fill(Theme.beech).frame(height: 10)
                                .overlay(alignment: .bottom) { Rectangle().fill(Theme.beechDark).frame(height: 2) }
                            Spacer()
                        }
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusM))
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 12) {
                            ForEach(Array(range), id: \.self) { day in
                                let date = cal.date(byAdding: .day, value: day - 1, to: first) ?? first
                                let key = Days.key(date, calendar: cal)
                                VStack(spacing: 2) {
                                    // 吊るした糸
                                    Rectangle().fill(Theme.inkSoft.opacity(0.4)).frame(width: 1, height: 6)
                                    MiniHoop(patternID: model.save.daily[key]?.patternID)
                                        .frame(width: 46, height: 46)
                                    Text("\(day)")
                                        .font(Theme.number(12))
                                        .foregroundStyle(key == model.today ? Theme.mistake : Theme.inkSoft)
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 22)
                        .padding(.bottom, 14)
                    }
                    HStack(spacing: 12) {
                        StatTile(value: "\(model.save.wallCount(month: model.now, calendar: cal))/\(range.count)", label: tr("今月", "This month"), symbol: "calendar")
                        StatTile(value: "\(model.streak)", label: tr("続けた日", "Day streak"), symbol: "flame.fill")
                        StatTile(value: "\(model.save.finished.count)", label: tr("仕上げた図案", "Patterns done"), symbol: "checkmark.seal.fill")
                    }
                    Text(tr("毎日の図案を仕上げると、その日の釘に枠がかかります。月末には 1 か月の刺繍がそろいます。", "Finish the daily pattern and its hoop goes on that day's nail. By month's end, the wall is full."))
                        .font(Theme.label(14))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }
}

// MARK: - 設定

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            SheetHeader(title: tr("設定", "Settings"))
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        Toggle(tr("音", "Sound"), isOn: $model.soundOn)
                        Toggle(tr("振動", "Haptics"), isOn: $model.hapticsOn)
                    }
                    .font(Theme.label(16))
                    .foregroundStyle(Theme.ink)
                    .tint(Theme.done)
                    .swatch()
                    VStack(alignment: .leading, spacing: 10) {
                        Text(tr("刺繍枠", "Hoop")).font(Theme.title(17)).foregroundStyle(Theme.ink)
                        HStack(spacing: 10) {
                            ForEach(HoopStyle.allCases) { style in
                                let locked = style.isPro && !model.isPro
                                Button {
                                    if locked { model.activeSheet = .paywall } else { model.hoop = style }
                                } label: {
                                    VStack(spacing: 4) {
                                        HoopView(style: style, lineWidth: 5) { Color.clear }
                                            .frame(width: 54, height: 54)
                                            .overlay {
                                                if locked { Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(Theme.walnut) }
                                            }
                                        Text(style.name).font(Theme.label(11, .semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.6)
                                    }
                                    .padding(6)
                                    .frame(maxWidth: .infinity)
                                    .background(RoundedRectangle(cornerRadius: Theme.radiusS).strokeBorder(model.hoop == style ? Theme.walnut : .clear, lineWidth: 2))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("hoop.\(style.rawValue)")
                            }
                        }
                    }
                    .swatch()
                    VStack(spacing: 10) {
                        Button {
                            model.activeSheet = .paywall
                        } label: {
                            Label(model.isPro ? tr("Pro を使っています。ありがとう", "You're Pro — thank you") : tr("Pro を見る", "See Pro"), systemImage: "sparkles")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SwatchButtonStyle())
                        .accessibilityIdentifier("main.seePro")
                        Button {
                            Task { await model.purchases.restore() }
                        } label: {
                            Label(tr("購入を復元", "Restore purchases"), systemImage: "arrow.clockwise").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SwatchButtonStyle())
                        Button {
                            model.activeSheet = .howto
                        } label: {
                            Label(tr("遊び方", "How to play"), systemImage: "questionmark.circle").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SwatchButtonStyle())
                        .accessibilityIdentifier("main.howto")
                    }
                    Text(tr("記録はこの端末の中だけに保存します。アカウント・広告・解析はありません。", "Your progress stays on this device. No accounts, ads, or analytics."))
                        .font(Theme.label(13))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }
}

// MARK: - Pro

struct PaywallSheet: View {
    @Environment(AppModel.self) private var model
    @State private var working = false
    @State private var note: String?

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: tr("ひと針ロジック Pro", "Stitch Logic Pro"))
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: -18) {
                        ForEach(["teaset", "fox", "lighthouse"], id: \.self) { id in
                            if let p = Catalog.pattern(id) {
                                HoopView(style: id == "fox" ? .brass : (id == "teaset" ? .oval : .round), lineWidth: 7) { EmbroideryView(pattern: p, holes: false) }
                                    .frame(width: 112, height: 112)
                                    .rotationEffect(.degrees(id == "fox" ? 0 : (id == "teaset" ? -7 : 7)))
                            }
                        }
                    }
                    .padding(.vertical, 6)
                    VStack(alignment: .leading, spacing: 12) {
                        benefit("square.grid.3x3.fill", trf("図案 %d 枚すべて（無料は %d 枚）", "All %d patterns (%d free)", Catalog.all.count, Catalog.freeIDs.count),
                                tr("15×15・20×20 の大きな図案と、季節の図案 10 枚", "Big 15×15 and 20×20 pieces, plus 10 seasonal ones"))
                        benefit("calendar", tr("過ぎた 30 日の毎日の図案", "The past 30 daily patterns"),
                                tr("縫いそびれた日も、壁の釘を埋められる", "Fill the nails on days you missed"))
                        benefit("circle.circle", tr("刺繍枠 3 種類", "3 more hoops"),
                                tr("くるみの楕円・白木の角枠・真鍮の丸枠", "Walnut oval, ash frame, brass hoop"))
                        benefit("heart.fill", tr("1 回きりの買い切り", "One purchase, forever"),
                                tr("広告も月額もなし。家族で共有できます", "No ads, no subscription. Family Sharing on"))
                    }
                    .swatch(padding: 16)
                    VStack(spacing: 0) {
                        compareRow("", tr("無料", "Free"), "Pro", header: true)
                        compareRow(tr("毎日の図案", "Daily pattern"), tr("今日・きのう", "Today, yesterday"), tr("過ぎた 30 日", "Past 30 days"))
                        compareRow(tr("図案集", "Pattern book"), trf("%d 枚", "%d", Catalog.freeIDs.count), trf("%d 枚", "%d", Catalog.all.count))
                        compareRow(tr("大きな図案", "Big pieces"), tr("おためし 1 枚", "1 trial"), "15×15 · 20×20")
                        compareRow(tr("刺繍枠", "Hoop"), "1", "4")
                    }
                    .swatch(padding: 10)
                    Text(trf("1 枚あたり約 ¥%d。広告も月額もありません。", "About ¥%d per pattern. No ads, no subscription.", 480 / (Catalog.all.count - Catalog.freeIDs.count) + 1))
                        .font(Theme.label(13, .semibold))
                        .foregroundStyle(Theme.ink)
                    Text(tr("「灯台」の図案は、買う前に 1 回試せます（図案集のふつう）。", "Try the Lighthouse pattern once before buying (Medium in the book)."))
                        .font(Theme.label(13))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let note {
                        Text(note).font(Theme.label(14, .semibold)).foregroundStyle(Theme.ink)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            VStack(spacing: 10) {
                if model.isPro {
                    Text(tr("Pro を使っています。ありがとう", "You're Pro — thank you"))
                        .font(Theme.title(17)).foregroundStyle(Theme.done)
                } else if let product = model.purchases.products.first {
                    Button {
                        working = true
                        Task {
                            let outcome = await model.purchases.purchase(product)
                            working = false
                            switch outcome {
                            case .purchased: note = tr("ありがとう。すべての図案が開きました", "Thank you! Every pattern is open.")
                            case .pending: note = tr("承認を待っています", "Waiting for approval")
                            case .failed: note = tr("購入できませんでした。もう一度お試しください", "The purchase didn't go through. Please try again.")
                            case .cancelled: break
                            }
                        }
                    } label: {
                        Text(trf("Pro にする %@（買い切り）", "Get Pro %@ (one-time)", product.displayPrice))
                    }
                    .buttonStyle(StitchButtonStyle())
                    .disabled(working)
                    .accessibilityIdentifier("main.buy")
                } else {
                    Text(model.purchases.loadState == .loading ? tr("読み込み中…", "Loading…") : tr("いまは購入できません。通信を確かめて、あとでもう一度", "Purchases aren't available right now. Check your connection and try later."))
                        .font(Theme.label(14, .semibold))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .swatch(padding: 8)
                }
                Button {
                    Task {
                        await model.purchases.restore()
                        note = model.isPro ? tr("購入を復元しました", "Purchase restored") : tr("復元できる購入はありませんでした", "No purchase to restore")
                    }
                } label: {
                    Text(tr("購入を復元", "Restore purchases")).frame(maxWidth: .infinity)
                }
                .buttonStyle(SwatchButtonStyle())
                .accessibilityIdentifier("main.restore")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
    }

    private func compareRow(_ a: String, _ b: String, _ c: String, header: Bool = false) -> some View {
        HStack {
            Text(a).frame(maxWidth: .infinity, alignment: .leading)
            Text(b).frame(width: 96)
            Text(c).frame(width: 104).foregroundStyle(header ? Theme.walnut : Theme.ink)
        }
        .font(header ? Theme.label(13, .bold) : Theme.label(13))
        .foregroundStyle(Theme.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { if !header { Rectangle().fill(Theme.swatchEdge.opacity(0.35)).frame(height: 0.5) } }
    }

    private func benefit(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(Theme.walnut).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.label(15, .semibold)).foregroundStyle(Theme.ink)
                Text(detail).font(Theme.label(13)).foregroundStyle(Theme.inkSoft)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - 遊び方

struct HowToSheet: View {
    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: tr("遊び方", "How to play"))
            ScrollView {
                VStack(spacing: 14) {
                    ExampleBoard().frame(width: 220, height: 220).swatch()
                    rule("1", tr("数字は、続けて縫う目の数。札の色が糸の色です。", "Each number is a run of stitches. The tag's color is the thread."))
                    rule("2", tr("同じ色の塊のあいだには、必ず 1 目以上のすき間。ちがう色はくっついてもよい。", "Runs of the same color need a gap between them. Different colors may touch."))
                    rule("3", tr("糸を選んで布をなぞると、まっすぐまとめて縫えます。縫わない目には「縫わない」の点を。", "Pick a thread and drag along a row or column. Mark empty cells with Skip."))
                    rule("4", tr("まちがえると糸が 1 本ほつれます。3 本ほつれると刺繍はほどけます。", "A wrong stitch frays a thread. Three, and the piece unravels."))
                    rule("5", tr("困ったら「糸通し」。確かな目を 1 列ぶん縫ってくれます（1 枚に 3 回）。", "Stuck? The Threader stitches one certain line (3 per piece)."))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
    }

    private func rule(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(n).font(Theme.number(15)).foregroundStyle(Theme.cream)
                .frame(width: 28, height: 28).background(Circle().fill(Theme.walnut))
            Text(text).font(Theme.label(15)).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

/// 5×5 の見本（遊び方と案内）
struct ExampleBoard: View {
    var revealed = 1.0
    static let pattern = Pattern(id: "example", ja: "見本", en: "Example", seasonal: false, threads: [.rose, .sage],
                                 art: [".r.r.", "rrrrr", "rrrrr", ".rrr.", "..g.."])
    var body: some View {
        let p = ExampleBoard.pattern
        let shown = Int((Double(p.stitchCount) * revealed).rounded())
        var marks: [Mark] = Array(repeating: .none, count: p.cellCount)
        var n = 0
        for i in p.cells.indices where p.cells[i] > 0 && n < shown {
            marks[i] = .stitch(p.cells[i], mended: false)
            n += 1
        }
        let board = Board(pattern: p, marks: marks)
        return GeometryReader { geo in
            let m = BoardMetrics(pattern: p, fit: geo.size)
            BoardCanvas(board: board, metrics: m)
                .frame(width: m.width, height: m.height)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityHidden(true)
    }
}
