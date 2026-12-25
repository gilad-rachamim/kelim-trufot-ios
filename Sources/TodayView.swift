import SwiftUI
import UIKit

struct DayChoice: Identifiable {
    let date: Date
    var id: Date { date }
}

struct TodayView: View {
    @ObservedObject var store: Store
    let now: Date
    let showGuide: () -> Void

    @State private var editing: Med?
    @State private var adding = false
    @State private var day: DayChoice?
    @State private var showList = false
    @State private var showAbout = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(dateTitle(now)).font(.title3).foregroundStyle(Color.soft)
                    if store.notificationsDenied { deniedCard }
                    PillBox(store: store, now: now) { day = DayChoice(date: $0) }
                    if store.meds.isEmpty { emptyCard } else { timeline }
                    Button { adding = true } label: { Label("הוספת תרופה", systemImage: "plus") }
                        .buttonStyle(BigButton(filled: store.meds.isEmpty))
                    Text("האפליקציה רק מזכירה את מה שהקלדתם. היא לא נותנת ייעוץ רפואי. בכל שאלה על תרופה, על שעה או על מנה שנשכחה, פנו לרופא או לרוקח.")
                        .font(.footnote).foregroundStyle(Color.soft)
                }
                .padding()
            }
            .background(Color.ice.ignoresSafeArea())
            .navigationTitle("התרופות שלי")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button { showList = true } label: { Label("כל התרופות", systemImage: "list.bullet") }
                        ShareLink(item: summary) { Label("שליחת מצב היום לבן משפחה", systemImage: "square.and.arrow.up") }
                        Button { showAbout = true } label: { Label("הגדרות ואודות", systemImage: "gearshape") }
                    } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel("עוד")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: showGuide) { Image(systemName: "questionmark.circle") }
                        .accessibilityLabel("מדריך")
                }
            }
            .sheet(isPresented: $adding) { EditMedView(store: store, med: nil) }
            .sheet(item: $editing) { EditMedView(store: store, med: $0) }
            .sheet(item: $day) { DayView(store: store, date: $0.date, now: now) }
            .sheet(isPresented: $showList) { MedListView(store: store) }
            .sheet(isPresented: $showAbout) { AboutView(store: store) }
            .alert("השמירה נכשלה", isPresented: $store.saveFailed) {
                Button("הבנתי", role: .cancel) {}
            } message: { Text("אולי אין מקום פנוי בטלפון. השינוי עלול להיעלם בסגירת האפליקציה.") }
        }
    }

    private func dateTitle(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: Locale(identifier: "he_IL")).weekday(.wide).day().month(.wide))
    }

    /// טקסט שהמשתמש בוחר לשלוח בעצמו, דרך חלון השיתוף של אייפון.
    private var summary: String {
        let doses = store.doses(on: now)
        let lines = doses.map { "\(Schedule.clock($0.minute)) \($0.med.name): \(store.isTaken($0) ? "סומן שנלקח" : "לא סומן")" }
        return (["מצב התרופות, \(dateTitle(now))"] + (lines.isEmpty ? ["אין מנות היום"] : lines)).joined(separator: "\n")
    }

    private var deniedCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("ההתראות כבויות, ולכן לא תגיע תזכורת", systemImage: "bell.slash.fill").font(.headline)
            Button("פתיחת ההגדרות") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
            .buttonStyle(BigButton(filled: false))
        }
        .padding()
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.red, lineWidth: 2))
    }

    private var emptyCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "pills.fill").font(.system(size: 44)).foregroundStyle(Color.amberInk).accessibilityHidden(true)
            Text("עוד אין תרופות").font(.title2.bold())
            Text("מוסיפים שם ושעה, וקבלת התזכורת תהיה אוטומטית.")
                .multilineTextAlignment(.center).foregroundStyle(Color.soft)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private var timeline: some View {
        let doses = store.doses(on: now)
        return VStack(alignment: .leading, spacing: 0) {
            if doses.isEmpty {
                Text("אין מנות מתוכננות להיום.").font(.title3).padding(.bottom, 8)
            }
            ForEach(DayPart.allCases, id: \.self) { part in
                let items = doses.filter { DayPart(minute: $0.minute) == part }
                if !items.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: part.symbol).foregroundStyle(Color.amberInk).frame(width: 24)
                            .accessibilityHidden(true)
                        Text(part.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    }
                    VStack(spacing: 10) {
                        ForEach(items) { dose in
                            DoseCard(store: store, dose: dose) { editing = dose.med }
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.leading, 20)
                    // ציר היום
                    .overlay(alignment: .leading) {
                        Capsule().fill(Color.iceDeep).frame(width: 4).padding(.leading, 10)
                    }
                }
            }
        }
    }
}

struct DoseCard: View {
    @ObservedObject var store: Store
    let dose: Dose
    var edit: (() -> Void)?

    var body: some View {
        let taken = store.taken[dose.id]
        VStack(alignment: .leading, spacing: 8) {
            Text(Schedule.clock(dose.minute)).font(.title.bold().monospacedDigit()).foregroundStyle(Color.amberInk)
            Text(dose.med.name).font(.title2.bold())
            if !dose.med.amount.isEmpty { Text(dose.med.amount).font(.title3) }
            if !dose.med.note.isEmpty { Text(dose.med.note).foregroundStyle(Color.soft) }
            if let taken {
                Label("נלקח, סומן ב-\(taken.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute()))",
                      systemImage: "checkmark.circle.fill")
                    .font(.headline)
                Button("ביטול הסימון") { store.setTaken(dose, false) }
                    .buttonStyle(.borderless).font(.body.weight(.semibold))
                    .frame(minHeight: 44)
                    .accessibilityLabel("ביטול הסימון של \(dose.med.name)")
                    .accessibilityIdentifier("undo-\(dose.med.name)")
            } else {
                Button {
                    store.setTaken(dose, true)
                    Click.play()
                } label: { Label("לקחתי", systemImage: "checkmark") }
                .buttonStyle(BigButton())
                .accessibilityLabel("לקחתי \(dose.med.name)")
                .accessibilityIdentifier("take-\(dose.med.name)")
            }
            if let edit {
                Button("עריכה", action: edit)
                    .buttonStyle(.borderless).frame(minHeight: 44)
                    .accessibilityLabel("עריכת \(dose.med.name)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(taken == nil ? Color.card : Color.iceDeep, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// יום אחד מהקופסה: אפשר לסמן גם אחרי מעשה, אבל לא מראש.
struct DayView: View {
    @ObservedObject var store: Store
    let date: Date
    let now: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let doses = store.doses(on: date)
        let future = date > now
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    if doses.isEmpty { Text("אין מנות ביום הזה.").font(.title3) }
                    if future && !doses.isEmpty { Text("יום שעוד לא הגיע. אפשר לסמן רק ביום עצמו.").foregroundStyle(Color.soft) }
                    ForEach(doses) { dose in
                        if future {
                            Text("\(Schedule.clock(dose.minute))  \(dose.med.name)")
                                .font(.title3).frame(maxWidth: .infinity, alignment: .leading)
                                .padding().background(Color.card, in: RoundedRectangle(cornerRadius: 14))
                        } else {
                            DoseCard(store: store, dose: dose)
                        }
                    }
                }
                .padding()
            }
            .background(Color.ice.ignoresSafeArea())
            .navigationTitle(date.formatted(Date.FormatStyle(locale: Locale(identifier: "he_IL")).weekday(.wide).day().month()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } } }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
