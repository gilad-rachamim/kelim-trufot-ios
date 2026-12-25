import XCTest
import UserNotifications
@testable import Trufot

final class TrufotTests: XCTestCase {
    private var cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Jerusalem")!
        return c
    }()

    private func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: s)!
    }

    private func med(_ name: String, _ times: [Int], days: Set<Int> = [1, 2, 3, 4, 5, 6, 7]) -> Med {
        Med(name: name, times: times, weekdays: days, created: date("2026-01-01 00:00"))
    }

    private func plan(_ meds: [Med], taken: Set<String> = [], now: String = "2026-03-01 07:00",
                      limit: Int = 64) -> [PlannedReminder] {
        Schedule.plan(meds, taken: taken, now: date(now), cal, limit: limit)
    }

    func testNeverMoreThan64() {
        let meds = (0..<30).map { i in med("m\(i)", (0..<8).map { $0 * 180 + i }) }
        let p = plan(meds)
        XCTAssertEqual(p.count, 64)
        XCTAssertEqual(Set(p.map(\.id)).count, 64, "מזהה כפול דורס התראה")
        XCTAssertEqual(p.map(\.date), p.map(\.date).sorted())
        XCTAssertEqual(p.last?.kind, .renew)
        XCTAssertEqual(p.filter { $0.kind == .dose }.count, 63)
        // גם אם מבקשים יותר
        XCTAssertEqual(plan(meds, limit: 500).count, 64)
    }

    func testLimitLeavesRoomForSnoozes() {
        let meds = [med("a", [480, 1200])]
        XCTAssertEqual(plan(meds, limit: 61).count, 61)
        XCTAssertTrue(plan(meds, limit: 0).isEmpty)
        XCTAssertEqual(plan(meds, limit: 1).map(\.kind), [.renew])
    }

    func testSameTimeSharesOneReminder() {
        let p = plan([med("a", [480]), med("b", [480]), med("c", [481])])
        XCTAssertEqual(p[0].medIDs.count, 2)
        XCTAssertEqual(p[1].medIDs.count, 1)
    }

    func testEmptyAndNoDays() {
        XCTAssertTrue(plan([]).isEmpty)
        XCTAssertTrue(plan([med("a", [480], days: [])]).isEmpty)
    }

    func testPastAndTakenAreSkipped() {
        let a = med("a", [360, 480, 1200])
        let p = plan([a], taken: [Schedule.key(a.id, "2026-03-01", 480)])
        XCTAssertEqual(p[0].date, date("2026-03-01 20:00"))
        XCTAssertEqual(p[1].date, date("2026-03-02 06:00"))
    }

    func testWeeklyMedicine() {
        // 2026-03-01 הוא יום ראשון; רק יום שלישי
        let p = plan([med("a", [540], days: [3])])
        XCTAssertEqual(p[0].date, date("2026-03-03 09:00"))
        XCTAssertEqual(p[1].date, date("2026-03-10 09:00"))
        XCTAssertLessThanOrEqual(p.count, 64)
    }

    func testClockChangeKeepsEveryDay() {
        // מעבר לשעון קיץ בישראל: 27.3.2026, השעה 02:30 לא קיימת
        let p = plan([med("a", [150])], now: "2026-03-25 12:00")
        XCTAssertEqual(Array(p.prefix(3)).map(\.day), ["2026-03-26", "2026-03-27", "2026-03-28"])
    }

    func testNoDosesBeforeTheMedWasAdded() {
        var a = med("a", [480])
        a.created = date("2026-03-05 15:00")
        XCTAssertTrue(Schedule.doses([a], on: date("2026-03-04 00:00"), cal).isEmpty)
        XCTAssertEqual(Schedule.doses([a], on: date("2026-03-05 00:00"), cal).count, 1)
    }

    func testDayParts() {
        XCTAssertEqual([300, 719, 720, 1020, 1260, 0, 299].map { DayPart(minute: $0) },
                       [.morning, .morning, .noon, .evening, .night, .night, .night])
    }

    @MainActor func testStoreKeepsDataAndActionMarksTaken() async {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        let store = Store(url: url, remind: false)
        let a = med("a", [480]), b = med("b", [480])
        store.upsert(a)
        store.upsert(b)
        await Reminders.shared.handle(action: Reminders.takenAction,
            info: ["day": "2026-03-01", "minute": 480, "meds": [a.id.uuidString, b.id.uuidString]], store: store)
        let again = Store(url: url, remind: false)
        XCTAssertEqual(again.meds.map(\.name), ["a", "b"])
        XCTAssertEqual(again.taken.count, 2)
        again.delete(a)
        XCTAssertEqual(Store(url: url, remind: false).taken.count, 1)
    }

    @MainActor func testDamagedFileIsKeptAside() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("t.json")
        try Data("{broken".utf8).write(to: url)
        XCTAssertTrue(Store(url: url, remind: false).meds.isEmpty)
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path).contains { $0.contains("bad-") })
    }

    @MainActor func testNotificationContentAndDone() {
        UserDefaults.standard.set(false, forKey: Reminders.hideNamesKey)
        let a = med("a", [480])
        let c = Reminders.content(names: ["סודי"], day: "2026-03-01", minute: 480, medIDs: [a.id])
        XCTAssertEqual(c.body, "סודי")
        XCTAssertEqual(c.categoryIdentifier, Reminders.category)
        XCTAssertFalse(Reminders.isDone(c.userInfo, meds: [a], taken: []))
        XCTAssertTrue(Reminders.isDone(c.userInfo, meds: [a], taken: [Schedule.key(a.id, "2026-03-01", 480)]))
        XCTAssertTrue(Reminders.isDone(c.userInfo, meds: [], taken: []))
        UserDefaults.standard.set(true, forKey: Reminders.hideNamesKey)
        XCTAssertFalse(Reminders.content(names: ["סודי"], day: "d", minute: 0, medIDs: []).body.contains("סודי"))
        UserDefaults.standard.removeObject(forKey: Reminders.hideNamesKey)
    }

    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
        XCTAssertNotNil(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
    }
}
