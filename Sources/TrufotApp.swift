import SwiftUI
import UIKit

@main
struct TrufotApp: App {
    @Environment(\.scenePhase) private var phase
    @AppStorage("seenGuide") private var seenGuide = false
    @StateObject private var store: Store
    @State private var now = Date()

    init() {
        TestHooks.reset()
        _store = StateObject(wrappedValue: Store.shared)
        TestHooks.seed(Store.shared)
        // חייב להיות מוגדר לפני סוף ההפעלה, כדי שלחיצה על התראה תגיע אלינו
        Reminders.shared.setUp()
    }

    var body: some Scene {
        WindowGroup {
            TodayView(store: store, now: now) { seenGuide = false }
                .fullScreenCover(isPresented: Binding(get: { !seenGuide }, set: { seenGuide = !$0 })) {
                    GuideView { seenGuide = true }
                        .environment(\.layoutDirection, .rightToLeft)
                        .environment(\.locale, Locale(identifier: "he_IL"))
                }
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(Color.amberInk)
                .onChange(of: phase) { _, p in
                    if p == .active { now = Date(); store.refresh() }
                }
                // חצות או שינוי שעון כשהאפליקציה פתוחה
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                    now = Date(); store.refresh()
                }
                .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { now = $0 }
        }
    }
}
