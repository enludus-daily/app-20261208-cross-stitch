import SwiftUI

/// 布と縫い目の描き方（盤・枠・壁で共通）
enum Stitches {
    /// クロスステッチの × の目。下の糸を少し暗く、上の糸につやを足す
    static func draw(_ ctx: inout GraphicsContext, rect: CGRect, color: Color, mended: Bool = false) {
        let inset = rect.width * 0.14
        let r = rect.insetBy(dx: inset, dy: inset)
        let w = max(1, rect.width * 0.24)
        var under = Path()
        under.move(to: CGPoint(x: r.minX, y: r.maxY))
        under.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        ctx.stroke(under, with: .color(color.opacity(0.82)), style: StrokeStyle(lineWidth: w, lineCap: .round))
        var over = Path()
        over.move(to: CGPoint(x: r.minX, y: r.minY))
        over.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        ctx.stroke(over, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round))
        if rect.width >= 9 {
            // 糸のつや
            var sheen = Path()
            sheen.move(to: CGPoint(x: r.minX + r.width * 0.18, y: r.minY + r.height * 0.1))
            sheen.addLine(to: CGPoint(x: r.minX + r.width * 0.5, y: r.minY + r.height * 0.42))
            ctx.stroke(sheen, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: max(0.6, w * 0.3), lineCap: .round))
        }
        if mended {
            // 直した目：糸の端の小さな結び目
            let d = max(2, rect.width * 0.22)
            ctx.fill(Path(ellipseIn: CGRect(x: rect.maxX - d * 1.1, y: rect.maxY - d * 1.1, width: d, height: d)), with: .color(Theme.mistake))
        }
    }

    /// 縫わない印：針で開けた小さな点
    static func drawSkip(_ ctx: inout GraphicsContext, rect: CGRect) {
        let d = max(1.6, rect.width * 0.16)
        ctx.fill(Path(ellipseIn: CGRect(x: rect.midX - d / 2, y: rect.midY - d / 2, width: d, height: d)), with: .color(Theme.inkSoft.opacity(0.55)))
    }

    /// 布（アイーダの目）。穴を四隅に
    static func drawCloth(_ ctx: inout GraphicsContext, size: Int, cell: CGFloat, origin: CGPoint = .zero, holes: Bool = true) {
        let total = CGFloat(size) * cell
        ctx.fill(Path(CGRect(x: origin.x, y: origin.y, width: total, height: total)), with: .color(Theme.aida))
        guard holes, cell >= 6 else { return }
        var dots = Path()
        let d = max(1, cell * 0.1)
        for r in 0...size {
            for c in 0...size {
                dots.addEllipse(in: CGRect(x: origin.x + CGFloat(c) * cell - d / 2, y: origin.y + CGFloat(r) * cell - d / 2, width: d, height: d))
            }
        }
        ctx.fill(dots, with: .color(Theme.aidaHole))
    }
}

/// 図案の刺繍（縫った所だけ、または全部）
struct EmbroideryView: View {
    let pattern: Pattern
    /// nil なら仕上がり（全部）
    var marks: [Mark]? = nil
    var holes = true

    var body: some View {
        Canvas { ctx, size in
            let cell = min(size.width, size.height) / CGFloat(pattern.size)
            let ox = (size.width - cell * CGFloat(pattern.size)) / 2
            let oy = (size.height - cell * CGFloat(pattern.size)) / 2
            Stitches.drawCloth(&ctx, size: pattern.size, cell: cell, origin: CGPoint(x: ox, y: oy), holes: holes)
            for i in pattern.cells.indices {
                let r = i / pattern.size, c = i % pattern.size
                let rect = CGRect(x: ox + CGFloat(c) * cell, y: oy + CGFloat(r) * cell, width: cell, height: cell)
                if let marks {
                    if case .stitch(let v, let mended) = marks[i], let t = pattern.thread(v) {
                        Stitches.draw(&ctx, rect: rect, color: t.color, mended: mended)
                    }
                } else if let t = pattern.thread(pattern.cells[i]) {
                    Stitches.draw(&ctx, rect: rect, color: t.color)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// 刺繍枠。中に布（content）を入れる
struct HoopView<Content: View>: View {
    var style: HoopStyle = .round
    var lineWidth: CGFloat = 10
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let inner = side - lineWidth * 2
            ZStack {
                shape.fill(Theme.aida)
                    .frame(width: inner + 2, height: innerHeight(inner) + 2)
                content
                    .frame(width: inner * 0.74, height: innerHeight(inner) * 0.74)
                // 布のたるみの影
                shape.stroke(Theme.weave.opacity(0.7), lineWidth: 3)
                    .frame(width: inner - 3, height: innerHeight(inner) - 3)
                    .blur(radius: 2)
                // 枠の木（内側と外側の 2 本の輪）
                shape.stroke(ring, lineWidth: lineWidth)
                    .frame(width: side - lineWidth, height: innerHeight(inner) + lineWidth)
                shape.stroke(ringEdge, lineWidth: 1)
                    .frame(width: side - lineWidth * 0.4, height: innerHeight(inner) + lineWidth * 1.6)
                // 留め金具
                if style != .square {
                    VStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 2).fill(Theme.brass)
                            .frame(width: lineWidth * 1.6, height: lineWidth * 1.3)
                        Capsule().fill(Theme.brass.opacity(0.9))
                            .frame(width: lineWidth * 0.5, height: lineWidth * 0.9)
                    }
                    .offset(y: -(innerHeight(inner) / 2 + lineWidth * 1.2))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(style == .oval ? 0.82 : 1, contentMode: .fit)
    }

    private func innerHeight(_ inner: CGFloat) -> CGFloat { style == .oval ? inner * 1.0 : inner }

    private var shape: AnyShape {
        switch style {
        case .round, .brass: AnyShape(Circle())
        case .oval: AnyShape(Ellipse())
        case .square: AnyShape(RoundedRectangle(cornerRadius: 6))
        }
    }

    private var ring: Color {
        switch style {
        case .round: Theme.beech
        case .oval: Theme.walnut
        case .square: Color(hex: 0xE2CFAE)
        case .brass: Theme.brass
        }
    }

    private var ringEdge: Color {
        switch style {
        case .brass: Color(hex: 0x8F6E28)
        case .oval: Theme.walnutDeep
        default: Theme.beechDark
        }
    }
}

/// 糸の束（かせ）。道具のボタン・手がかりの色見本
struct SkeinView: View {
    let color: Color
    var selected = false
    var dimmed = false

    var body: some View {
        ZStack {
            // ねじった糸
            Capsule().fill(color)
            Canvas { ctx, size in
                var p = Path()
                var x: CGFloat = -size.height
                while x < size.width {
                    p.move(to: CGPoint(x: x, y: size.height))
                    p.addLine(to: CGPoint(x: x + size.height * 0.8, y: 0))
                    x += 5
                }
                ctx.stroke(p, with: .color(.black.opacity(0.12)), lineWidth: 1)
                var s = Path()
                s.move(to: CGPoint(x: 4, y: size.height * 0.28))
                s.addLine(to: CGPoint(x: size.width - 4, y: size.height * 0.28))
                ctx.stroke(s, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
            .clipShape(Capsule())
            // 紙の帯
            Rectangle().fill(Theme.cream)
                .frame(width: 9)
                .overlay(Rectangle().fill(color.opacity(0.5)).frame(width: 9, height: 2))
        }
        .opacity(dimmed ? 0.4 : 1)
        .overlay(
            Capsule().strokeBorder(Theme.walnutDeep, lineWidth: selected ? 2.5 : 0)
                .padding(-4)
        )
        .scaleEffect(selected ? 1.08 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.65), value: selected)
    }
}

/// のこりの糸（3 本の針と糸。ほつれた分は点線）
struct ThreadsLeftView: View {
    let left: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<Board.maxMistakes, id: \.self) { i in
                Canvas { ctx, size in
                    let ok = i < left
                    // 針
                    var needle = Path()
                    needle.move(to: CGPoint(x: size.width * 0.75, y: 2))
                    needle.addLine(to: CGPoint(x: size.width * 0.75, y: size.height - 2))
                    ctx.stroke(needle, with: .color(Theme.inkSoft.opacity(ok ? 0.9 : 0.4)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    // 糸
                    var thread = Path()
                    thread.move(to: CGPoint(x: size.width * 0.75, y: 4))
                    thread.addCurve(to: CGPoint(x: 2, y: size.height - 3),
                                    control1: CGPoint(x: 0, y: size.height * 0.2),
                                    control2: CGPoint(x: size.width, y: size.height * 0.7))
                    ctx.stroke(thread, with: .color(ok ? Theme.mistake : Theme.inkSoft.opacity(0.45)),
                               style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: ok ? [] : [2, 3]))
                }
                .frame(width: 16, height: 26)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(trf("のこりの糸 %d 本", "%d threads left", left))
    }
}
