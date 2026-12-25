import Foundation

/// תרופה כפי שהמשתמש הקליד אותה. האפליקציה לא מפרשת ולא ממליצה.
struct Med: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var amount: String = ""
    var note: String = ""
    var times: [Int]                                   // דקות מחצות
    var weekdays: Set<Int> = [1, 2, 3, 4, 5, 6, 7]     // 1 = יום ראשון
    var created = Date()
}

enum DayPart: Int, CaseIterable {
    case morning, noon, evening, night

    init(minute: Int) {
        switch minute / 60 {
        case 5..<12: self = .morning
        case 12..<17: self = .noon
        case 17..<21: self = .evening
        default: self = .night
        }
    }

    var title: String { ["בוקר", "צהריים", "ערב", "לילה"][rawValue] }
    var symbol: String { ["sunrise.fill", "sun.max.fill", "sunset.fill", "moon.stars.fill"][rawValue] }
}

/// מנה אחת: תרופה, יום ושעה.
struct Dose: Identifiable, Hashable {
    let med: Med
    let day: String
    let minute: Int
    var id: String { Schedule.key(med.id, day, minute) }
}

struct PlannedReminder: Equatable {
    enum Kind: Equatable { case dose, renew }
    let id: String
    let kind: Kind
    let date: Date
    let day: String
    let minute: Int
    let medIDs: [UUID]
}

/// חישוב טהור, בלי מסך ובלי התראות, כדי שאפשר לבדוק אותו.
enum Schedule {
    /// iOS שומרת לכל אפליקציה 64 התראות ממתינות לכל היותר, והשאר נזרקות בשקט.
    static let systemLimit = 64

    static func key(_ med: UUID, _ day: String, _ minute: Int) -> String { "\(med.uuidString)|\(day)|\(minute)" }

    static func dayString(_ date: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    static func clock(_ minute: Int) -> String { String(format: "%02d:%02d", minute / 60, minute % 60) }

    /// המנות של יום אחד, לפי השעה. יום שלפני הוספת התרופה לא נספר.
    static func doses(_ meds: [Med], on date: Date, _ cal: Calendar) -> [Dose] {
        let day = dayString(date, cal)
        let weekday = cal.component(.weekday, from: date)
        return meds
            .filter { $0.weekdays.contains(weekday) && cal.startOfDay(for: $0.created) <= cal.startOfDay(for: date) }
            .flatMap { med in Set(med.times).map { Dose(med: med, day: day, minute: $0) } }
            .sorted { ($0.minute, $0.med.name) < ($1.minute, $1.med.name) }
    }

    /// ההתראות הקרובות, לפי הסדר, לא יותר מ-limit. תרופות באותה שעה חולקות התראה אחת.
    /// אם יש עוד אחריהן, המקום האחרון הוא תזכורת לפתוח את האפליקציה כדי להמשיך.
    static func plan(_ meds: [Med], taken: Set<String>, now: Date, _ cal: Calendar,
                     limit: Int = systemLimit) -> [PlannedReminder] {
        let limit = min(limit, systemLimit)
        guard limit > 0, !meds.isEmpty else { return [] }
        var out: [PlannedReminder] = []
        let today = cal.startOfDay(for: now)
        for offset in 0..<400 where out.count <= limit {
            guard let date = cal.date(byAdding: .day, value: offset, to: today) else { break }
            let open = doses(meds, on: date, cal).filter { !taken.contains($0.id) }
            for (minute, group) in Dictionary(grouping: open, by: \.minute).sorted(by: { $0.key < $1.key }) {
                guard let fire = cal.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: date),
                      fire > now else { continue }
                let day = group[0].day
                out.append(PlannedReminder(id: "dose|\(day)|\(minute)", kind: .dose, date: fire, day: day,
                                           minute: minute, medIDs: group.map(\.med.id)))
            }
        }
        guard out.count > limit else { return out }
        var cut = Array(out.prefix(limit - 1))
        let last = cut.last?.date ?? out[0].date.addingTimeInterval(-60)
        let renew = last.addingTimeInterval(60)
        let c = cal.dateComponents([.hour, .minute], from: renew)
        cut.append(PlannedReminder(id: "renew", kind: .renew, date: renew, day: dayString(renew, cal),
                                   minute: c.hour! * 60 + c.minute!, medIDs: []))
        return cut
    }
}
