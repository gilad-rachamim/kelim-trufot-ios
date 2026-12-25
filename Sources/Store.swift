import Foundation
import UserNotifications

/// כל המידע נשמר בקובץ אחד בטלפון. אין שרת ואין חשבון.
@MainActor
final class Store: ObservableObject {
    static let shared = Store(url: URL.applicationSupportDirectory.appendingPathComponent("trufot.json"))

    private struct Saved: Codable {
        var meds: [Med] = []
        var taken: [String: Date] = [:]
    }

    @Published private(set) var meds: [Med] = []
    @Published private(set) var taken: [String: Date] = [:]
    @Published private(set) var notificationsDenied = false
    @Published var saveFailed = false

    private let url: URL
    private let remind: Bool
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = Locale(identifier: "he_IL")
        c.firstWeekday = 1
        c.timeZone = .autoupdatingCurrent
        return c
    }()

    /// remind = false בבדיקות יחידה, כדי לא לגעת בהתראות של המערכת.
    init(url: URL, remind: Bool = true) {
        self.url = url
        self.remind = remind
        if let data = try? Data(contentsOf: url) {
            if let saved = try? JSONDecoder().decode(Saved.self, from: data) {
                meds = saved.meds
                taken = saved.taken
            } else {
                // קובץ פגום: שומרים עותק בצד ולא דורסים אותו
                try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("bad-\(Int(Date().timeIntervalSince1970))"))
            }
        }
    }

    private func save() {
        // סימונים ישנים (מעל 60 יום) נמחקים כדי שהקובץ לא יגדל בלי סוף
        let cutoff = Date().addingTimeInterval(-60 * 86400)
        taken = taken.filter { $0.value > cutoff }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(Saved(meds: meds, taken: taken)).write(to: url, options: .atomic)
        } catch { saveFailed = true }
        refresh()
    }

    func upsert(_ med: Med) {
        if let i = meds.firstIndex(where: { $0.id == med.id }) { meds[i] = med } else { meds.append(med) }
        save()
    }

    func delete(_ med: Med) {
        meds.removeAll { $0.id == med.id }
        taken = taken.filter { !$0.key.hasPrefix(med.id.uuidString) }
        save()
    }

    func isTaken(_ dose: Dose) -> Bool { taken[dose.id] != nil }

    func setTaken(_ dose: Dose, _ value: Bool, at date: Date = Date()) {
        taken[dose.id] = value ? date : nil
        save()
    }

    /// "לקחתי" מתוך ההתראה: מסמן את כל התרופות של אותה התראה.
    func markTaken(medIDs: [UUID], day: String, minute: Int) {
        for id in medIDs where meds.contains(where: { $0.id == id }) {
            taken[Schedule.key(id, day, minute)] = Date()
        }
        save()
    }

    func doses(on date: Date) -> [Dose] { Schedule.doses(meds, on: date, calendar) }

    func refresh() {
        guard remind else { return }
        Reminders.shared.reschedule(meds: meds, taken: Set(taken.keys), calendar: calendar) { [weak self] denied in
            self?.notificationsDenied = denied
        }
    }
}
