import SwiftUI

/// 盤の大きさの計算（手がかりの幅を含めて、画面に収まる 1 マスの大きさ）
struct BoardMetrics {
    let size: Int
    let rowClueSlots: Int
    let colClueSlots: Int
    let cell: CGFloat
    var clue: CGFloat { cell * 0.92 }
    var gridOrigin: CGPoint { CGPoint(x: CGFloat(rowClueSlots) * clue + 4, y: CGFloat(colClueSlots) * clue + 4) }
    var width: CGFloat { gridOrigin.x + CGFloat(size) * cell }
    var height: CGFloat { gridOrigin.y + CGFloat(size) * cell }

    init(pattern: Pattern, fit: CGSize) {
        size = pattern.size
        rowClueSlots = max(1, pattern.rowClues.map(\.count).max() ?? 1)
        colClueSlots = max(1, pattern.colClues.map(\.count).max() ?? 1)
        let w = (fit.width - 4) / (CGFloat(rowClueSlots) * 0.92 + CGFloat(size))
        let h = (fit.height - 4) / (CGFloat(colClueSlots) * 0.92 + CGFloat(size))
        cell = max(8, floor(min(w, h, 44)))
    }
}

struct PlayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if let board = model.board {
            VStack(spacing: 0) {
                topBar(board)
                if sizeClass == .regular {
                    HStack(alignment: .top, spacing: 24) {
                        BoardArea(board: board)
                            .frame(maxHeight: 640)
                        SidePanel(board: board)
                            .frame(width: 300)
                    }
                    .padding(.horizontal, 24)
                } else {
                    BoardArea(board: board, footer: true)
                        .padding(.horizontal, 10)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ToolBar(board: board)
            }
            .overlay(alignment: .top) { BannerView().padding(.top, 64) }
        }
    }

    private func topBar(_ board: Board) -> some View {
        HStack(spacing: 10) {
            Button {
                model.quit()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.swatch).overlay(Circle().strokeBorder(Theme.swatchEdge, style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])).padding(3)))
            }
            .accessibilityLabel(tr("閉じる", "Close"))
            .accessibilityIdentifier("main.quit")
            VStack(alignment: .leading, spacing: 1) {
                Text(model.boardDay != nil ? tr("今日の図案", "Today's pattern") : tr("図案集", "Pattern book"))
                    .font(Theme.title(17))
                    .foregroundStyle(Theme.ink)
                Text(trf("%@・%d×%d・糸 %d 色", "%@ · %d×%d · %d colors", board.pattern.tier.label, board.size, board.size, board.pattern.threads.count))
                    .font(Theme.label(13))
                    .foregroundStyle(Theme.inkSoft)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            ThreadsLeftView(left: board.threadsLeft)
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }
}

/// 盤：手がかりと布。ドラッグでまとめて縫う。15×15 からは 2 本指で拡大
struct BoardArea: View {
    @Environment(AppModel.self) private var model
    let board: Board
    /// 普通の iPhone：盤のすぐ下に進み具合を置く（画面の下を空けない）
    var footer = false
    @State private var pinchStart: CGFloat?
    @State private var panStart: CGSize?

    var body: some View {
        GeometryReader { geo in
            let m = BoardMetrics(pattern: board.pattern, fit: CGSize(width: geo.size.width, height: geo.size.height - (footer ? 100 : 0)))
            VStack(spacing: 10) {
                BoardCanvas(board: board, metrics: m)
                    .frame(width: m.width, height: m.height)
                    .contentShape(Rectangle())
                    .gesture(drawGesture(m))
                    .modifier(Shake(amount: model.still ? 0 : 7, tick: model.shakeTick))
                    .scaleEffect(model.zoom)
                    .offset(model.pan)
                    .zIndex(1)
                if footer {
                    CompactProgress(board: board)
                        .padding(.horizontal, 6)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            .clipped()
            .contentShape(Rectangle())
            .simultaneousGesture(pinch)
            .animation(model.still ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: model.zoom)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trf("盤 %d×%d、縫った目 %d / %d", "Board %d by %d, %d of %d stitches", board.size, board.size, board.stitched, board.pattern.stitchCount))
        .accessibilityIdentifier("board")
    }

    private func cellAt(_ p: CGPoint, _ m: BoardMetrics) -> (Int, Int)? {
        let x = p.x - m.gridOrigin.x, y = p.y - m.gridOrigin.y
        guard x >= 0, y >= 0 else { return nil }
        let c = Int(x / m.cell), r = Int(y / m.cell)
        guard r < m.size, c < m.size else { return nil }
        return (r, c)
    }

    private func drawGesture(_ m: BoardMetrics) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { v in
                if model.moving {
                    if panStart == nil { panStart = model.pan }
                    let s = panStart ?? .zero
                    model.pan = CGSize(width: s.width + v.translation.width * model.zoom, height: s.height + v.translation.height * model.zoom)
                    return
                }
                guard let cell = cellAt(v.location, m) else { return }
                let (r, c) = cell
                if model.boardStrokeIdle {
                    model.beginStroke(at: r * m.size + c)
                } else {
                    model.continueStroke(row: r, col: c)
                }
            }
            .onEnded { _ in
                panStart = nil
                model.endStroke()
            }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                guard board.size > 10 else { return }
                if pinchStart == nil { pinchStart = model.zoom }
                model.setZoom((pinchStart ?? 1) * v.magnification)
            }
            .onEnded { _ in pinchStart = nil }
    }
}

/// 盤を描く（布の目は軽く、縫い目は Canvas で足す）
struct BoardCanvas: View {
    let board: Board
    let metrics: BoardMetrics

    var body: some View {
        Canvas { ctx, _ in
            let m = metrics
            let p = board.pattern
            let o = m.gridOrigin
            // 手がかりの帯（生成りの布のラベル）
            let bandColor = Theme.swatch
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: o.y, width: o.x - 2, height: CGFloat(m.size) * m.cell), cornerRadius: 6), with: .color(bandColor))
            ctx.fill(Path(roundedRect: CGRect(x: o.x, y: 0, width: CGFloat(m.size) * m.cell, height: o.y - 2), cornerRadius: 6), with: .color(bandColor))
            // 布
            Stitches.drawCloth(&ctx, size: m.size, cell: m.cell, origin: o)
            // 5 目ごとの太い目印（チャコペンの線）
            var guide = Path()
            for k in stride(from: 0, through: m.size, by: 5) {
                let v = CGFloat(k) * m.cell
                guide.move(to: CGPoint(x: o.x + v, y: o.y)); guide.addLine(to: CGPoint(x: o.x + v, y: o.y + CGFloat(m.size) * m.cell))
                guide.move(to: CGPoint(x: o.x, y: o.y + v)); guide.addLine(to: CGPoint(x: o.x + CGFloat(m.size) * m.cell, y: o.y + v))
            }
            ctx.stroke(guide, with: .color(Color(hex: 0x8FA8C8).opacity(0.75)), lineWidth: 1)
            var thin = Path()
            for k in 0...m.size where k % 5 != 0 {
                let v = CGFloat(k) * m.cell
                thin.move(to: CGPoint(x: o.x + v, y: o.y)); thin.addLine(to: CGPoint(x: o.x + v, y: o.y + CGFloat(m.size) * m.cell))
                thin.move(to: CGPoint(x: o.x, y: o.y + v)); thin.addLine(to: CGPoint(x: o.x + CGFloat(m.size) * m.cell, y: o.y + v))
            }
            ctx.stroke(thin, with: .color(Theme.weave.opacity(0.55)), lineWidth: 0.5)
            // 印
            for i in board.marks.indices {
                let r = i / m.size, c = i % m.size
                let rect = CGRect(x: o.x + CGFloat(c) * m.cell, y: o.y + CGFloat(r) * m.cell, width: m.cell, height: m.cell)
                switch board.marks[i] {
                case .none: break
                case .cross: Stitches.drawSkip(&ctx, rect: rect)
                case .stitch(let v, let mended):
                    if let t = p.thread(v) { Stitches.draw(&ctx, rect: rect, color: t.color, mended: mended) }
                }
            }
            // 手がかり（糸の色の札に、数字）
            let chip = m.clue - 2
            let fontSize = max(8, min(17, chip * 0.62))
            for r in 0..<m.size {
                let clues = p.rowClues[r]
                let done = board.rowDone(r)
                for (k, cl) in clues.enumerated() {
                    let slot = m.rowClueSlots - clues.count + k
                    let rect = CGRect(x: CGFloat(slot) * m.clue + 1, y: o.y + CGFloat(r) * m.cell + (m.cell - chip) / 2, width: chip, height: chip)
                    drawChip(&ctx, rect: rect, clue: cl, pattern: p, done: done, fontSize: fontSize)
                }
            }
            for c in 0..<m.size {
                let clues = p.colClues[c]
                let done = board.colDone(c)
                for (k, cl) in clues.enumerated() {
                    let slot = m.colClueSlots - clues.count + k
                    let rect = CGRect(x: o.x + CGFloat(c) * m.cell + (m.cell - chip) / 2, y: CGFloat(slot) * m.clue + 1, width: chip, height: chip)
                    drawChip(&ctx, rect: rect, clue: cl, pattern: p, done: done, fontSize: fontSize)
                }
            }
            // 空の列は 0 の札
            for r in 0..<m.size where p.rowClues[r].isEmpty {
                let rect = CGRect(x: CGFloat(m.rowClueSlots - 1) * m.clue + 1, y: o.y + CGFloat(r) * m.cell + (m.cell - chip) / 2, width: chip, height: chip)
                ctx.draw(Text("0").font(.system(size: fontSize, weight: .bold, design: .rounded)).foregroundStyle(Theme.inkSoft.opacity(0.6)), at: CGPoint(x: rect.midX, y: rect.midY))
            }
            for c in 0..<m.size where p.colClues[c].isEmpty {
                let rect = CGRect(x: o.x + CGFloat(c) * m.cell + (m.cell - chip) / 2, y: CGFloat(m.colClueSlots - 1) * m.clue + 1, width: chip, height: chip)
                ctx.draw(Text("0").font(.system(size: fontSize, weight: .bold, design: .rounded)).foregroundStyle(Theme.inkSoft.opacity(0.6)), at: CGPoint(x: rect.midX, y: rect.midY))
            }
        }
    }

    private func drawChip(_ ctx: inout GraphicsContext, rect: CGRect, clue: Clue, pattern: Pattern, done: Bool, fontSize: CGFloat) {
        guard let t = pattern.thread(clue.color) else { return }
        let shape = Path(roundedRect: rect, cornerRadius: rect.width * 0.28)
        ctx.fill(shape, with: .color(t.color.opacity(done ? 0.28 : 1)))
        let ink: Color = done ? Theme.inkSoft : (t.isLight ? Theme.ink : Theme.cream)
        ctx.draw(Text("\(clue.length)").font(.system(size: fontSize, weight: .heavy, design: .rounded)).foregroundStyle(ink),
                 at: CGPoint(x: rect.midX, y: rect.midY))
    }
}

/// まちがえたときの横揺れ（減衰）
struct Shake: ViewModifier {
    let amount: CGFloat
    let tick: Int
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: tick) { view, x in
            view.offset(x: x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-amount, duration: 0.05)
                LinearKeyframe(amount * 0.85, duration: 0.07)
                LinearKeyframe(-amount * 0.6, duration: 0.07)
                LinearKeyframe(amount * 0.35, duration: 0.07)
                LinearKeyframe(0, duration: 0.08)
            }
        }
    }
}

/// 広い画面の右側：縫った所だけの刺繍（仕上がりの予想）と糸の残り
struct SidePanel: View {
    @Environment(AppModel.self) private var model
    let board: Board

    var body: some View {
        VStack(spacing: 16) {
            HoopView(style: model.hoop, lineWidth: 9) {
                EmbroideryView(pattern: board.pattern, marks: board.marks, holes: false)
            }
            .frame(width: 220, height: 220)
            Text(trf("縫った目 %d / %d", "Stitched %d / %d", board.stitched, board.pattern.stitchCount))
                .font(Theme.number(16))
                .foregroundStyle(Theme.ink)
            VStack(spacing: 8) {
                ForEach(Array(board.pattern.threads.enumerated()), id: \.offset) { i, t in
                    let total = board.pattern.cells.filter { $0 == i + 1 }.count
                    let doneCount = board.marks.enumerated().filter { k, m in board.pattern.cells[k] == i + 1 && m != .none }.count
                    HStack(spacing: 10) {
                        SkeinView(color: t.color, dimmed: doneCount == total)
                            .frame(width: 44, height: 18)
                        Text(t.name).font(Theme.label(14)).foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(doneCount)/\(total)").font(Theme.number(14)).foregroundStyle(Theme.inkSoft)
                    }
                }
            }
            .swatch()
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
    }
}

/// 普通の iPhone の盤の下：縫った所だけの刺繍と、糸の進み具合
struct CompactProgress: View {
    @Environment(AppModel.self) private var model
    let board: Board

    var body: some View {
        HStack(spacing: 14) {
            HoopView(style: model.hoop, lineWidth: 5) {
                EmbroideryView(pattern: board.pattern, marks: board.marks, holes: false)
            }
            .frame(width: 70, height: 70)
            VStack(alignment: .leading, spacing: 6) {
                Text(trf("縫った目 %d / %d", "Stitched %d / %d", board.stitched, board.pattern.stitchCount))
                    .font(Theme.number(15))
                    .foregroundStyle(Theme.ink)
                // 糸の色ごとの進み（色糸の帯）
                HStack(spacing: 3) {
                    ForEach(Array(board.pattern.threads.enumerated()), id: \.offset) { i, t in
                        let total = board.pattern.cells.filter { $0 == i + 1 }.count
                        let done = board.marks.filter { $0 == .stitch(i + 1, mended: false) || $0 == .stitch(i + 1, mended: true) }.count
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(t.color.opacity(0.22))
                                Capsule().fill(t.color).frame(width: g.size.width * CGFloat(done) / CGFloat(max(1, total)))
                            }
                        }
                        .frame(height: 8)
                        .frame(maxWidth: .infinity)
                    }
                }
                Text(board.isStarted ? tr("数字の札がうすくなった列は、もう縫い終わり", "Faded tags mean that line is done")
                                     : tr("いちばん大きい数字の列から縫うと早い", "Start with the biggest numbers"))
                    .font(Theme.label(12, .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .swatch(padding: 10)
        .accessibilityElement(children: .combine)
    }
}

/// 下に固定した道具：糸のかせ・縫わない・戻す・糸通し・拡大と移動
struct ToolBar: View {
    @Environment(AppModel.self) private var model
    let board: Board

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: board.pattern.threads.count > 6 ? 6 : 12) {
                    ForEach(Array(board.pattern.threads.enumerated()), id: \.offset) { i, t in
                        Button {
                            model.select(.thread(i + 1))
                        } label: {
                            SkeinView(color: t.color, selected: model.tool == .thread(i + 1) && !model.moving)
                                .frame(maxWidth: 52)
                                .frame(height: 24)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(trf("%@ の糸で縫う", "Stitch with %@", t.name))
                        .accessibilityIdentifier("tool.thread\(i + 1)")
                    }
                    Button {
                        model.select(.cross)
                    } label: {
                        let on = model.tool == .cross && !model.moving
                        VStack(spacing: 2) {
                            Circle().fill(Theme.inkSoft).frame(width: 7, height: 7)
                            Text(tr("縫わない", "Skip")).font(Theme.label(11, .semibold)).foregroundStyle(Theme.ink)
                        }
                        .frame(width: 64, height: 40)
                        .background(RoundedRectangle(cornerRadius: Theme.radiusS).fill(Theme.aida))
                        .overlay(RoundedRectangle(cornerRadius: Theme.radiusS).strokeBorder(on ? Theme.walnutDeep : Theme.swatchEdge, lineWidth: on ? 2.5 : 1))
                        .scaleEffect(on ? 1.06 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("main.skip")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
            HStack(spacing: 10) {
                Button { model.undo() } label: {
                    Label(tr("戻す", "Undo"), systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SwatchButtonStyle())
                .disabled(model.lastStroke.isEmpty)
                .opacity(model.lastStroke.isEmpty ? 0.55 : 1)
                .accessibilityIdentifier("main.undo")
                Button { model.useHint() } label: {
                    Label(trf("糸通し %d", "Threader %d", board.hintsLeft), systemImage: "wand.and.sparkles")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(SwatchButtonStyle())
                .disabled(board.hintsLeft == 0 || board.isOver)
                .opacity(board.hintsLeft == 0 ? 0.55 : 1)
                .accessibilityIdentifier("main.hint")
                if board.size > 10 {
                    Button {
                        if model.zoom <= 1.01 {
                            model.setZoom(1.8)
                            model.moving = true
                        } else {
                            model.moving.toggle()
                        }
                    } label: {
                        Label(model.moving ? tr("移動中", "Moving") : tr("拡大・移動", "Zoom"), systemImage: model.moving ? "hand.draw.fill" : "plus.magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SwatchButtonStyle())
                    .accessibilityIdentifier("main.zoom")
                }
            }
            .labelStyle(.titleAndIcon)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 16)
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            // 机の木の縁
            LinearGradient(colors: [Theme.beech.opacity(0.55), Theme.beech.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .overlay(alignment: .top) { Rectangle().fill(Theme.beechDark.opacity(0.6)).frame(height: 1.5) }
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

/// 上に出る一言（糸がほつれた・糸通し）
struct BannerView: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        if let text = model.banner {
            Text(text)
                .font(Theme.label(14, .semibold))
                .foregroundStyle(Theme.cream)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Capsule().fill(Theme.walnutDeep.opacity(0.94)))
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
        }
    }
}
