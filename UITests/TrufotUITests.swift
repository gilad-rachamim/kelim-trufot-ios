import XCTest

final class TrufotUITests: XCTestCase {
    private var app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() { continueAfterFailure = false }

    private func launch(_ env: [String: String] = ["UITEST_RESET": "1"], guide: Bool = false) {
        app.launchEnvironment = env
        app.launchArguments = guide ? [] : ["-seenGuide", "YES"]
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func audit(_ name: String) {
        shot(name)
        do {
            try app.performAccessibilityAudit { issue in
                print("AUDIT \(name): \(issue.compactDescription) | \(issue.element?.label ?? "-")")
                return true // מדווחים, לא מפילים
            }
        } catch { print("AUDIT \(name): failed to run \(error)") }
    }

    private func element(_ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func has(_ part: String, _ wait: TimeInterval = 10) -> Bool { element(part).waitForExistence(timeout: wait) }

    private func tap(_ button: XCUIElement) {
        // רשימת טופס טוענת שורות רק כשמגיעים אליהן
        if !button.waitForExistence(timeout: 5) {
            for _ in 0..<8 where !button.exists { app.swipeUp() }
        }
        XCTAssertTrue(button.waitForExistence(timeout: 10), "missing \(button)")
        for _ in 0..<8 where !button.isHittable { app.swipeUp() }
        for _ in 0..<12 where !button.isHittable { app.swipeDown() }
        button.tap()
    }

    /// פריט בתפריט: בלי גלילה, כי גלילה סוגרת את התפריט. אם הגיליון הקודם עוד נסגר, פותחים שוב.
    private func menu(_ item: String, shot name: String? = nil) {
        let entry = button(item)
        for _ in 0..<3 where !entry.exists {
            sleep(1)
            button("עוד").tap()
            _ = entry.waitForExistence(timeout: 5)
        }
        if let name { shot(name) }
        entry.tap()
    }

    private func button(_ label: String) -> XCUIElement { app.buttons[label].firstMatch }

    private func answerPermission() {
        let allow = springboard.buttons["Allow"]
        if allow.waitForExistence(timeout: 5) { allow.tap() }
    }

    private func addMed(_ name: String) {
        tap(button("הוספת תרופה"))
        let field = app.textFields["name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(name)
        XCTAssertTrue(button("שמירה").isHittable, "המקלדת מסתירה את השמירה")
        audit("edit-\(name)")
        button("שמירה").tap()
        answerPermission()
    }

    func testFirstRunGuideAndHelpButton() {
        launch(guide: true)
        audit("0-guide")
        tap(button("הבא"))
        tap(button("הבא"))
        shot("0-guide-last")
        tap(button("מתחילים"))
        XCTAssertTrue(has("עוד אין תרופות"))
        audit("1-empty")
        button("מדריך").tap()
        tap(button("דלג"))
        XCTAssertTrue(has("עוד אין תרופות"))
    }

    func testAddTakeUndoPersistDelete() {
        launch()
        addMed("בדיקה")
        XCTAssertTrue(app.buttons["take-בדיקה"].waitForExistence(timeout: 10))
        tap(app.buttons["take-בדיקה"])
        XCTAssertTrue(has("כל המנות סומנו"), "תא היום לא נסגר")
        XCTAssertTrue(has("נלקח"))
        audit("2-taken")
        app.terminate()
        launch([:])
        XCTAssertTrue(has("נלקח"), "הסימון לא נשמר")
        tap(app.buttons["undo-בדיקה"])
        XCTAssertTrue(app.buttons["take-בדיקה"].waitForExistence(timeout: 10))
        // SwiftUI עוטף ערכים משולבים בסימני כיווניות נסתרים, לכן מחפשים בחלקים
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "עריכת", "בדיקה")).firstMatch)
        tap(button("מחיקת התרופה"))
        tap(app.buttons.matching(identifier: "מחיקה").firstMatch)
        XCTAssertTrue(has("עוד אין תרופות"))
    }

    func testTimelineBoxAndSheets() {
        launch(["UITEST_RESET": "1", "UITEST_SEED": "1"])
        XCTAssertTrue(has("ויטמין D"))
        audit("3-timeline")
        app.swipeUp()
        shot("3-timeline-2")
        app.swipeUp()
        shot("3-timeline-3")
        let today = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "day-", "היום")).firstMatch
        tap(today)
        XCTAssertTrue(button("סגור").waitForExistence(timeout: 10))
        audit("4-day")
        button("סגור").tap()
        for _ in 0..<4 { app.swipeDown() }
        menu("כל התרופות", shot: "5-menu")
        audit("6-list")
        tap(button("סגור"))
        menu("הגדרות ואודות")
        XCTAssertTrue(has("מיזם") || has("התראות"))
        audit("7-about")
    }

    func testDeniedNotificationsAreExplained() {
        launch(["UITEST_RESET": "1", "UITEST_SEED": "1", "UITEST_NOTIF": "denied"])
        XCTAssertTrue(has("ההתראות כבויות"))
        audit("8-denied")
    }

    /// מקצה לקצה: התראה אמיתית מגיעה, ו"לקחתי" מתוכה מסמן באפליקציה.
    func testRealNotificationTakenButton() {
        launch(["UITEST_RESET": "1", "UITEST_SOON": "1"])
        addMed("התראה")
        XCTAssertTrue(app.buttons["take-התראה"].waitForExistence(timeout: 10))
        sleep(3)
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "הגיע הזמן")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 180), "ההתראה לא הגיעה")
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = "9-banner"
        a.lifetime = .keepAlways
        add(a)
        banner.press(forDuration: 1.5)
        let taken = springboard.buttons["לקחתי"].firstMatch
        XCTAssertTrue(taken.waitForExistence(timeout: 10), "אין כפתור לקחתי על ההתראה")
        shot("9-actions")
        XCTAssertTrue(springboard.buttons["דחה 10 דקות"].firstMatch.exists)
        taken.tap()
        sleep(3)
        app.activate()
        XCTAssertTrue(has("נלקח", 20), "הכפתור בהתראה לא סימן")
    }
}
