import SwiftUI

/// 最初の 3 枚：数字で縫う → 色と間違い → 壁に飾る
struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            Group {
                switch model.onboardingPage {
                case 0: page(tr("数字の手がかりで、ひと針ずつ", "Stitch by the numbers"),
                             tr("行と列の数字は、続けて縫う目の数。推理で確かな目を縫っていくと、布に絵が浮かびます。", "The numbers tell you how many stitches run in a row or column. Stitch only what's certain and a picture appears.")) {
                    ExampleBoard(revealed: 0.6).frame(width: 230, height: 230)
                }
                case 1: page(tr("札の色が、糸の色", "The tag color is the thread"),
                             tr("糸を選んでなぞると、まっすぐまとめて縫えます。まちがえると糸が 1 本ほつれ、3 本でほどけます。", "Pick a thread and drag to stitch a line. A wrong stitch frays a thread — three and it unravels.")) {
                    VStack(spacing: 18) {
                        HStack(spacing: 12) {
                            ForEach([ThreadColor.rose, .mustard, .cornflower, .forest], id: \.self) { t in
                                SkeinView(color: t.color, selected: t == .rose).frame(width: 56, height: 24)
                            }
                        }
                        ThreadsLeftView(left: 2).scaleEffect(1.5)
                    }
                    .frame(height: 230)
                }
                default: page(tr("仕上げて、壁に飾る", "Finish it, hang it"),
                              tr("毎日ひとつ、全員同じ図案。仕上げた刺繍は枠ごと「わたしの壁」へ。1 か月で 30 枠の壁になります。", "One shared pattern every day. Each finished piece goes on your wall — a month of hoops.")) {
                    HStack(spacing: -14) {
                        ForEach(["teapot", "bird", "house"], id: \.self) { id in
                            if let p = Catalog.pattern(id) {
                                HoopView(lineWidth: 7) { EmbroideryView(pattern: p, holes: false) }
                                    .frame(width: 104, height: 104)
                                    .rotationEffect(.degrees(id == "bird" ? 0 : (id == "teapot" ? -6 : 6)))
                                    .offset(y: id == "bird" ? -10 : 6)
                            }
                        }
                    }
                    .frame(height: 230)
                }
                }
            }
            .transition(.opacity)
            Spacer(minLength: 12)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule().fill(i == model.onboardingPage ? Theme.walnut : Theme.swatchEdge)
                            .frame(width: i == model.onboardingPage ? 22 : 8, height: 8)
                    }
                }
                if model.onboardingPage < 2 {
                    Button {
                        withAnimation(model.still ? nil : .easeOut(duration: 0.25)) { model.onboardingPage += 1 }
                        Sound.play(.tap, on: model.soundOn)
                    } label: { Text(tr("つぎへ", "Next")) }
                    .buttonStyle(StitchButtonStyle())
                    .accessibilityIdentifier("main.onboardNext")
                } else {
                    Button {
                        withAnimation(model.still ? nil : .easeOut(duration: 0.35)) { model.onboarded = true }
                        Sound.play(.line, on: model.soundOn)
                    } label: { Text(tr("机に向かう", "Sit down at the table")) }
                    .buttonStyle(StitchButtonStyle())
                    .accessibilityIdentifier("main.onboardStart")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
    }

    private func page<Art: View>(_ title: String, _ body: String, @ViewBuilder art: () -> Art) -> some View {
        VStack(spacing: 22) {
            art()
            Text(title)
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(body)
                .font(Theme.label(16))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 28)
        }
    }
}
