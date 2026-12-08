import SwiftUI

/// 色糸。手がかりの数字の色・縫い目の色になる
enum ThreadColor: String, CaseIterable, Sendable, Codable {
    case rose, blush, terracotta, mustard, sage, forest, cornflower, navy, lavender, walnut, charcoal, teal, sky, silver

    var hex: UInt32 {
        switch self {
        case .rose: 0xD4475F
        case .blush: 0xF09AAD
        case .terracotta: 0xD7743F
        case .mustard: 0xE3AE2F
        case .sage: 0x86AD62
        case .forest: 0x3D7A4E
        case .cornflower: 0x4F7FC4
        case .navy: 0x2C3F6E
        case .lavender: 0x9A80CC
        case .walnut: 0x7D5034
        case .charcoal: 0x36312F
        case .teal: 0x2F9693
        case .sky: 0x8DB8DF
        case .silver: 0x9AA0A8
        }
    }

    var color: Color { Color(hex: hex) }

    /// 明るい糸の上の数字は濃い色、暗い糸の上は生成り
    var isLight: Bool {
        switch self {
        case .blush, .mustard, .sage, .sky, .silver: true
        default: false
        }
    }

    var name: String {
        switch self {
        case .rose: tr("ローズ", "Rose")
        case .blush: tr("さくら色", "Blush")
        case .terracotta: tr("テラコッタ", "Terracotta")
        case .mustard: tr("マスタード", "Mustard")
        case .sage: tr("セージ", "Sage")
        case .forest: tr("フォレスト", "Forest")
        case .cornflower: tr("コーンフラワー", "Cornflower")
        case .navy: tr("ネイビー", "Navy")
        case .lavender: tr("ラベンダー", "Lavender")
        case .walnut: tr("くるみ", "Walnut")
        case .charcoal: tr("チャコール", "Charcoal")
        case .teal: tr("ティール", "Teal")
        case .sky: tr("そら色", "Sky")
        case .silver: tr("ぎん鼠", "Silver")
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}
