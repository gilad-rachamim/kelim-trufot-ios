import Foundation
import UserNotifications

/// התראות מקומיות בלבד: נקבעות בטלפון, בלי שום שרת.
@MainActor
final class Reminders: NSObject {
    static let shared = Reminders()
    static let category = "dose"
    static let takenAction = "taken"
    static let snoozeAction = "snooze"
    static let snoozeMinutes = 10
    static let hideNamesKey = "hideNames"

    private let center = UNUserNotificationCenter.current()
    private var job: Task<Void, Never>?

    func setUp() {
        center.delegate = self
        let taken = UNNotificationAction(identifier: Self.takenAction, title: "לקחתי", options: [])
        let snooze = UNNotificationAction(identifier: Self.snoozeAction, title: "דחה \(Self.snoozeMinutes) דקות", options: [])
        center.setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: [taken, snooze],
                                                                 intentIdentifiers: [], options: [])])
    }

    /// שואלים רק כשנשמרה תרופה, כלומר כשבאמת צריך.
    func askPermission() async {
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    static func content(names: [String], day: String, minute: Int, medIDs: [UUID]) -> UNMutableNotificationContent {
        let c = UNMutableNotificationContent()
        c.title = "הגיע הזמן \(Schedule.clock(minute))"
        let hide = UserDefaults.standard.bool(forKey: hideNamesKey)
        c.body = hide || names.isEmpty ? "יש תזכורת לתרופה" : names.joined(separator: ", ")
        c.sound = .default
        c.categoryIdentifier = category
        c.userInfo = ["day": day, "minute": minute, "meds": medIDs.map(\.uuidString)]
        return c
    }

    private func names(_ ids: [UUID], _ meds: [Med]) -> [String] {
        ids.compactMap { id in
            meds.first { $0.id == id }.map { $0.amount.isEmpty ? $0.name : "\($0.name) (\($0.amount))" }
        }
    }

    /// מוחק ובונה מחדש את התור. הריצות משורשרות כדי ששתי קריאות לא יתערבבו.
    func reschedule(meds: [Med], taken: Set<String>, calendar: Calendar, status: @escaping @MainActor (Bool) -> Void) {
        let previous = job
        job = Task {
            await previous?.value
            var denied = await center.notificationSettings().authorizationStatus == .denied
#if DEBUG
            if ProcessInfo.processInfo.environment["UITEST_NOTIF"] == "denied" { denied = true }
#endif
            status(denied)
            let pending = await center.pendingNotificationRequests()
            var drop: [String] = []
            var snoozes = 0
            for request in pending {
                if request.identifier.hasPrefix("snooze|") {
                    // דחייה נשארת רק כל עוד יש בה תרופה שלא סומנה
                    if Self.isDone(request.content.userInfo, meds: meds, taken: taken) {
                        drop.append(request.identifier)
                    } else { snoozes += 1 }
                } else {
                    drop.append(request.identifier)
                }
            }
            center.removePendingNotificationRequests(withIdentifiers: drop)
            let shown = await center.deliveredNotifications()
            center.removeDeliveredNotifications(withIdentifiers: shown
                .filter { Self.isDone($0.request.content.userInfo, meds: meds, taken: taken) }
                .map(\.request.identifier))
            for item in Schedule.plan(meds, taken: taken, now: Date(), calendar, limit: Schedule.systemLimit - snoozes) {
                let content: UNMutableNotificationContent
                if item.kind == .renew {
                    content = UNMutableNotificationContent()
                    content.title = "כדי שהתזכורות ימשיכו"
                    content.body = "פתחו את האפליקציה. אייפון מאפשר לקבוע מספר מוגבל של התראות מראש."
                    content.sound = .default
                } else {
                    content = Self.content(names: names(item.medIDs, meds), day: item.day,
                                           minute: item.minute, medIDs: item.medIDs)
                }
                let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
            }
        }
    }

    static func isDone(_ info: [AnyHashable: Any], meds: [Med], taken: Set<String>) -> Bool {
        guard let day = info["day"] as? String, let minute = info["minute"] as? Int,
              let raw = info["meds"] as? [String] else { return false }
        return raw.compactMap(UUID.init(uuidString:)).allSatisfy { id in
            !meds.contains { $0.id == id } || taken.contains(Schedule.key(id, day, minute))
        }
    }

    func waitForSchedule() async { await job?.value }

    func handle(action: String, info: [AnyHashable: Any], store: Store) async {
        guard let day = info["day"] as? String, let minute = info["minute"] as? Int,
              let raw = info["meds"] as? [String] else { return }
        let ids = raw.compactMap(UUID.init(uuidString:))
        if action == Self.takenAction {
            store.markTaken(medIDs: ids, day: day, minute: minute)
        } else if action == Self.snoozeAction {
            let content = Self.content(names: names(ids, store.meds), day: day, minute: minute, medIDs: ids)
            content.title = "תזכורת נוספת, \(Schedule.clock(minute))"
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: Double(Self.snoozeMinutes * 60), repeats: false)
            // אם התור מלא, מפנים מקום לדחייה (התור נבנה מחדש מיד אחר כך)
            let pending = await center.pendingNotificationRequests()
            if pending.count >= Schedule.systemLimit {
                center.removePendingNotificationRequests(withIdentifiers: ["renew"])
            }
            try? await center.add(UNNotificationRequest(identifier: "snooze|\(day)|\(minute)", content: content, trigger: trigger))
            store.refresh()
        }
        await waitForSchedule()
    }
}

// על התהליך הראשי: אחרת iOS קורסת כשהתשובה חוזרת מחוט אחר
extension Reminders: @preconcurrency UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let action = response.actionIdentifier
        let info = response.notification.request.content.userInfo
        await handle(action: action, info: info, store: Store.shared)
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
