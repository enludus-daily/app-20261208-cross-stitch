import Foundation

/// 毎日の図案（日付で決まる・全員同じ）。1 週間で やさしい 4・ふつう 2・むずかしい 1
enum Daily {
    /// 数え始めの日（2026-12-01）
    static let epoch: DateComponents = DateComponents(year: 2026, month: 12, day: 1)
    /// 曜日の並び（0 から）。日曜＝むずかしい
    static let week: [Tier] = [.small, .medium, .small, .small, .medium, .small, .large]

    static func dayIndex(_ date: Date, calendar: Calendar = .current) -> Int {
        guard let start = calendar.date(from: epoch) else { return 0 }
        let a = calendar.startOfDay(for: start), b = calendar.startOfDay(for: date)
        return calendar.dateComponents([.day], from: a, to: b).day ?? 0
    }

    static func tier(forIndex day: Int) -> Tier {
        week[((day % 7) + 7) % 7]
    }

    static func pattern(forIndex day: Int) -> Pattern {
        let tier = tier(forIndex: day)
        let pool = Catalog.pool(tier)
        // その段の何回目か
        let weekNo = Int((Double(day) / 7).rounded(.down))
        let pos = ((day % 7) + 7) % 7
        let perWeek = week.filter { $0 == tier }.count
        let rank = week.prefix(pos).filter { $0 == tier }.count
        let n = weekNo * perWeek + rank
        // 散らす（数と互いに素の歩幅）
        let step = stride(for: pool.count)
        let i = ((n * step) % pool.count + pool.count) % pool.count
        return pool[i]
    }

    static func pattern(for date: Date, calendar: Calendar = .current) -> Pattern {
        pattern(forIndex: dayIndex(date, calendar: calendar))
    }

    static func stride(for count: Int) -> Int {
        for s in [7, 5, 3, 11, 13, 1] where gcd(s, count) == 1 { return s }
        return 1
    }

    static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
}

/// 日付の文字列（保存のかぎ）
enum Days {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func offset(_ date: Date, days: Int, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: days, to: date) ?? date
    }
}
