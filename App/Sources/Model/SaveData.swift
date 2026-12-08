import Foundation

/// 途中の盤
struct SavedBoard: Codable, Equatable, Sendable {
    var marks: [Int]
    var mistakes: Int
    var hints: Int
}

/// 仕上がった 1 枚
struct Finished: Codable, Equatable, Sendable {
    var patternID: String
    var mistakes: Int
    var day: String?
}

/// 端末の中だけに保存する（UserDefaults の JSON 1 つ）
struct SaveData: Codable, Equatable, Sendable {
    /// 図案 → いちばん少ない間違いの数
    var finished: [String: Int] = [:]
    /// 日付 → その日の図案を仕上げた
    var daily: [String: Finished] = [:]
    /// 途中（図案、または daily:<日付>）
    var progress: [String: SavedBoard] = [:]
    var best = 0
    var trialUsed = false

    mutating func record(pattern: Pattern, mistakes: Int, day: String?) {
        let prev = finished[pattern.id]
        finished[pattern.id] = min(prev ?? Int.max, mistakes)
        if let day {
            daily[day] = Finished(patternID: pattern.id, mistakes: mistakes, day: day)
        }
    }

    /// 今日（まだなら昨日）から続けて仕上げた日数
    func streak(today: Date, calendar: Calendar = .current) -> Int {
        var day = today
        if daily[Days.key(day, calendar: calendar)] == nil {
            day = Days.offset(day, days: -1, calendar: calendar)
        }
        var n = 0
        while daily[Days.key(day, calendar: calendar)] != nil {
            n += 1
            day = Days.offset(day, days: -1, calendar: calendar)
        }
        return n
    }

    /// その月の壁に飾った数
    func wallCount(month date: Date, calendar: Calendar = .current) -> Int {
        let c = calendar.dateComponents([.year, .month], from: date)
        let prefix = String(format: "%04d-%02d-", c.year ?? 0, c.month ?? 0)
        return daily.keys.filter { $0.hasPrefix(prefix) }.count
    }

    static let key = "save.v1"

    static func load() -> SaveData {
        guard let data = UserDefaults.standard.data(forKey: key),
              let save = try? JSONDecoder().decode(SaveData.self, from: data) else { return SaveData() }
        return save
    }

    func store() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: SaveData.key)
        }
    }
}
