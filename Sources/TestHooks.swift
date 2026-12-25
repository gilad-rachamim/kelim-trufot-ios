import Foundation
import UserNotifications

/// ווים לבדיקות אוטומטיות. בבנייה של אפל (Release) אין להם שום השפעה.
enum TestHooks {
    @MainActor static func reset() {
#if DEBUG
        guard ProcessInfo.processInfo.environment["UITEST_RESET"] == "1", let id = Bundle.main.bundleIdentifier else { return }
        UserDefaults.standard.removePersistentDomain(forName: id)
        try? FileManager.default.removeItem(at: URL.applicationSupportDirectory.appendingPathComponent("trufot.json"))
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
#endif
    }

    @MainActor static func seed(_ store: Store) {
#if DEBUG
        guard ProcessInfo.processInfo.environment["UITEST_SEED"] == "1", store.meds.isEmpty else { return }
        store.upsert(Med(name: "ויטמין D", amount: "כמוסה אחת", note: "עם האוכל", times: [8 * 60]))
        store.upsert(Med(name: "תרופה לדוגמה", amount: "חצי כדור", times: [13 * 60, 20 * 60]))
        store.upsert(Med(name: "טיפות עיניים", times: [22 * 60 + 30]))
#endif
    }

    /// 08:00. בבדיקת ההתראה: שתי דקות מעכשיו.
    static var defaultMinute: Int {
#if DEBUG
        if ProcessInfo.processInfo.environment["UITEST_SOON"] == "1" {
            let c = Calendar.current.dateComponents([.hour, .minute], from: Date().addingTimeInterval(120))
            return c.hour! * 60 + c.minute!
        }
#endif
        return 8 * 60
    }
}
