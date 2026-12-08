import SwiftUI

/// 窓辺の午後の手芸の机：生成りの布・ぶなの刺繍枠・色糸・やわらかな日差し
enum Theme {
    // 布と机
    static let linen = Color(hex: 0xF2E8D5)
    static let linenDeep = Color(hex: 0xE7D9BF)
    static let weave = Color(hex: 0xD9C7A6)
    static let aida = Color(hex: 0xFAF4E8)
    static let aidaHole = Color(hex: 0xD8C9AE)
    static let sun = Color(hex: 0xFFF7E2)
    static let swatch = Color(hex: 0xFBF6EC)
    static let swatchEdge = Color(hex: 0xC9AE86)
    // 木
    static let beech = Color(hex: 0xD2A06A)
    static let beechDark = Color(hex: 0xA8743F)
    static let walnut = Color(hex: 0x6B4630)
    static let walnutDeep = Color(hex: 0x4E3222)
    static let brass = Color(hex: 0xC9A048)
    // 文字（明るい地に小さい灰色を置かない。濃いくるみ色）
    static let ink = Color(hex: 0x3A2A1F)
    static let inkSoft = Color(hex: 0x5E4636)
    static let cream = Color(hex: 0xFFF8EA)
    // 状態
    static let mistake = Color(hex: 0xC2394F)
    static let done = Color(hex: 0x3D7A4E)

    // 角丸の段階
    static let radiusS: CGFloat = 8
    static let radiusM: CGFloat = 14
    static let radiusL: CGFloat = 24

    // 書体：見出しはセリフ（刺繍の図案帳のラベル）、数字は丸ゴシックの太字
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .serif) }
    static func label(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight, design: .default) }
    static func number(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
}

/// 生成りの布と、窓の格子の影が落ちる午後の光（1 回だけ描く）
struct LinenBackground: View, Equatable {
    nonisolated static func == (a: LinenBackground, b: LinenBackground) -> Bool { true }

    var body: some View {
        Canvas(rendersAsynchronously: false) { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.linen))
            // 布の目（横と縦の細い糸）
            var weave = Path()
            var y: CGFloat = 0
            while y < size.height { weave.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.6)); y += 3.2 }
            ctx.fill(weave, with: .color(Theme.weave.opacity(0.22)))
            var warp = Path()
            var x: CGFloat = 0
            while x < size.width { warp.addRect(CGRect(x: x, y: 0, width: 0.6, height: size.height)); x += 3.2 }
            ctx.fill(warp, with: .color(Theme.weave.opacity(0.14)))
            // 窓から差す光（斜めの 2 枚のガラス）
            for k in 0..<2 {
                let w = size.width * 0.42
                let x0 = size.width * (0.05 + CGFloat(k) * 0.48)
                var pane = Path()
                pane.move(to: CGPoint(x: x0, y: -20))
                pane.addLine(to: CGPoint(x: x0 + w, y: -20))
                pane.addLine(to: CGPoint(x: x0 + w + size.height * 0.35, y: size.height * 0.72))
                pane.addLine(to: CGPoint(x: x0 + size.height * 0.35, y: size.height * 0.72))
                pane.closeSubpath()
                ctx.fill(pane, with: .linearGradient(Gradient(colors: [Theme.sun.opacity(0.75), Theme.sun.opacity(0)]),
                                                     startPoint: CGPoint(x: x0, y: 0), endPoint: CGPoint(x: x0 + size.height * 0.3, y: size.height * 0.72)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 主なボタン：くるみ色の布に、生成りの糸でぐるりと縫った縁（ランニングステッチ）
struct StitchButtonStyle: ButtonStyle {
    var fill: Color = Theme.walnut
    var text: Color = Theme.cream
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.title(18))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous).fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusM - 4, style: .continuous)
                            .strokeBorder(text.opacity(0.75), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [5, 4]))
                            .padding(4)
                    )
                    .shadow(color: Theme.walnutDeep.opacity(0.25), radius: configuration.isPressed ? 1 : 4, y: configuration.isPressed ? 1 : 3)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 小さなボタン：布の端切れ（生成り）にくるみ色の縫い目
struct SwatchButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.label(14, .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusS + 2, style: .continuous).fill(Theme.swatch)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusS, style: .continuous)
                        .strokeBorder(Theme.swatchEdge, style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                        .padding(3))
            )
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// 布の端切れのカード（白いカード＋影にしない。生成りの布に縫い目の縁）
struct Swatch: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusM, style: .continuous)
                    .fill(Theme.swatch)
                    .overlay(RoundedRectangle(cornerRadius: Theme.radiusM - 5, style: .continuous)
                        .strokeBorder(Theme.swatchEdge.opacity(0.9), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                        .padding(5))
            )
    }
}

extension View {
    func swatch(padding: CGFloat = 14) -> some View { modifier(Swatch(padding: padding)) }
}
