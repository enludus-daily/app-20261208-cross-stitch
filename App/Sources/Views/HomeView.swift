import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                if sizeClass == .regular {
                    HStack(alignment: .top, spacing: 28) {
                        todayCard.frame(maxWidth: 420)
                        VStack(spacing: 16) {
                            statsRow
                            WallStrip()
                            pastRow
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 8)
                } else {
                    VStack(spacing: 16) {
                        todayCard
                        statsRow
                        WallStrip()
                        pastRow
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 4)
                    .padding(.bottom, 16)
                }
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("ひと針ロジック", "Stitch Logic"))
                    .font(Theme.title(28))
                    .foregroundStyle(Theme.ink)
                Text(model.now.formatted(.dateTime.month(.wide).day().weekday(.wide).locale(Lang.locale)))
                    .font(Theme.label(14))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var todayCard: some View {
        let p = model.todayPattern
        let done = model.todayDone
        let progress = model.save.progress["daily:" + model.today]
        let stitched = progress?.marks.filter { $0 > 0 }.count ?? 0
        return VStack(spacing: 12) {
            HStack {
                Text(tr("今日の図案", "Today's pattern"))
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Spacer()
                TierTag(tier: p.tier)
            }
            HoopView(style: model.hoop, lineWidth: 12) {
                if done {
                    EmbroideryView(pattern: p)
                } else if let progress {
                    EmbroideryView(pattern: p, marks: progress.marks.map(Mark.init(code:)))
                } else {
                    // まだ縫っていない布：大きさだけ見せる
                    EmbroideryView(pattern: p, marks: Array(repeating: .none, count: p.cellCount))
                }
            }
            .frame(maxWidth: 270)
            .padding(.vertical, 6)
            HStack(spacing: 8) {
                ForEach(Array(p.threads.enumerated()), id: \.offset) { _, t in
                    SkeinView(color: t.color).frame(width: 40, height: 16)
                }
            }
            .accessibilityHidden(true)
            Text(done
                 ? trf("仕上げた：%@。壁に飾ってあります", "Finished: %@. It's on your wall.", p.name)
                 : (progress != nil
                    ? trf("縫った目 %d / %d。つづきから", "%d of %d stitched — pick up where you left off", stitched, p.stitchCount)
                    : trf("%d×%d の布に、糸 %d 色。何が浮かぶかは縫ってのお楽しみ", "A %d×%d cloth and %d threads. What appears is a surprise.", p.size, p.size, p.threads.count)))
                .font(Theme.label(14))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .swatch(padding: 18)
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            StatTile(value: "\(model.streak)", label: tr("続けた日", "Day streak"), symbol: "flame.fill")
            StatTile(value: "\(model.save.wallCount(month: model.now, calendar: model.calendar))", label: tr("今月の壁", "On the wall"), symbol: "square.grid.3x3.fill")
            StatTile(value: "\(model.save.finished.count)/\(Catalog.all.count)", label: tr("仕上げた図案", "Patterns done"), symbol: "checkmark.seal.fill")
        }
    }

    /// きのうの図案（無料）と、それより前（Pro）
    private var pastRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("過ぎた日の図案", "Past days"))
                .font(Theme.title(17))
                .foregroundStyle(Theme.ink)
            HStack(spacing: 10) {
                ForEach(Array(model.pastDays(4).enumerated()), id: \.offset) { k, day in
                    let back = k + 1
                    let done = model.save.daily[day.key] != nil
                    let open = model.canOpenDay(back: back)
                    Button {
                        if open { model.open(day.pattern, day: day.key) } else { model.activeSheet = .paywall }
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                Circle().fill(Theme.aida).overlay(Circle().strokeBorder(Theme.beech, lineWidth: 4))
                                if done {
                                    EmbroideryView(pattern: day.pattern, holes: false).padding(12)
                                } else if !open {
                                    Image(systemName: "lock.fill").foregroundStyle(Theme.inkSoft)
                                } else {
                                    Text("\(day.pattern.size)").font(Theme.number(15)).foregroundStyle(Theme.inkSoft)
                                }
                            }
                            .frame(width: 62, height: 62)
                            Text(day.date.formatted(.dateTime.month(.defaultDigits).day().locale(Lang.locale)))
                                .font(Theme.label(12, .semibold))
                                .foregroundStyle(Theme.inkSoft)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("past.\(back)")
                }
            }
        }
        .swatch()
    }

    private var bottomBar: some View {
        VStack(spacing: 10) {
            Button {
                if model.todayDone { model.activeSheet = .collection } else { model.openToday() }
            } label: {
                Label(model.todayDone ? tr("図案集から縫う", "Stitch from the book")
                      : (model.save.progress["daily:" + model.today] != nil ? tr("つづきを縫う", "Keep stitching") : tr("今日の図案を縫う", "Stitch today's pattern")),
                      systemImage: model.todayDone ? "book.closed.fill" : "scissors")
            }
            .buttonStyle(StitchButtonStyle())
            .accessibilityIdentifier("main.start")
            HStack(spacing: 10) {
                barButton(tr("図案集", "Pattern book"), "book.closed", "main.collection") { model.activeSheet = .collection }
                barButton(tr("わたしの壁", "My wall"), "square.grid.3x3", "main.wall") { model.activeSheet = .wall }
                barButton(tr("設定", "Settings"), "gearshape", "main.settings") { model.activeSheet = .settings }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Theme.beech.opacity(0.5), Theme.beech.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .top) { Rectangle().fill(Theme.beechDark.opacity(0.6)).frame(height: 1.5) }
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func barButton(_ title: String, _ symbol: String, _ id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .labelStyle(.titleAndIcon)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SwatchButtonStyle())
        .accessibilityIdentifier(id)
    }
}

struct TierTag: View {
    let tier: Tier
    var body: some View {
        Text(trf("%@ %d×%d", "%@ %d×%d", tier.label, tier.rawValue, tier.rawValue))
            .font(Theme.label(12, .bold))
            .foregroundStyle(Theme.cream)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(tier == .large ? Theme.mistake : (tier == .medium ? Theme.walnut : Theme.done)))
    }
}

struct StatTile: View {
    let value: String
    let label: String
    let symbol: String
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 14)).foregroundStyle(Theme.walnut)
            Text(value).font(Theme.number(22)).foregroundStyle(Theme.ink).contentTransition(.numericText())
            Text(label).font(Theme.label(12, .semibold)).foregroundStyle(Theme.inkSoft).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .swatch(padding: 10)
    }
}

/// 今週の壁（7 日ぶんの小さな枠）
struct WallStrip: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("わたしの壁（この 7 日）", "My wall (last 7 days)"))
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.ink)
                Spacer()
            }
            HStack(spacing: 6) {
                ForEach((0..<7).reversed(), id: \.self) { back in
                    let d = Days.offset(model.now, days: -back, calendar: model.calendar)
                    let key = Days.key(d, calendar: model.calendar)
                    VStack(spacing: 3) {
                        MiniHoop(patternID: model.save.daily[key]?.patternID)
                            .frame(width: 40, height: 40)
                        Text(d.formatted(.dateTime.weekday(.narrow).locale(Lang.locale)))
                            .font(Theme.label(11, .semibold))
                            .foregroundStyle(back == 0 ? Theme.ink : Theme.inkSoft)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .swatch()
    }
}

/// 壁にかけた小さな枠（空なら釘だけ）
struct MiniHoop: View {
    let patternID: String?
    var body: some View {
        ZStack {
            if let id = patternID, let p = Catalog.pattern(id) {
                Circle().fill(Theme.aida)
                EmbroideryView(pattern: p, holes: false).padding(6)
                Circle().strokeBorder(Theme.beech, lineWidth: 3)
            } else {
                Circle().strokeBorder(Theme.swatchEdge, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                Circle().fill(Theme.inkSoft.opacity(0.5)).frame(width: 4, height: 4)
            }
        }
    }
}
