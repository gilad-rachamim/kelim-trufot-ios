import SwiftUI

struct EditMedView: View {
    @ObservedObject var store: Store
    let med: Med?
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amount = ""
    @State private var note = ""
    @State private var times: [Time] = [Time(minute: TestHooks.defaultMinute)]
    @State private var weekdays: Set<Int> = [1, 2, 3, 4, 5, 6, 7]
    @State private var confirmDelete = false

    struct Time: Identifiable {
        let id = UUID()
        var minute: Int
    }

    private let days = ["ראשון", "שני", "שלישי", "רביעי", "חמישי", "שישי", "שבת"]
    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool { !trimmed.isEmpty && !times.isEmpty && !weekdays.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section("התרופה") {
                    TextField("שם התרופה", text: $name).font(.title3).accessibilityIdentifier("name")
                    TextField("כמות, כמו שרשום לכם (לא חובה)", text: $amount).accessibilityIdentifier("amount")
                    TextField("הערה, למשל: אחרי האוכל (לא חובה)", text: $note, axis: .vertical).accessibilityIdentifier("note")
                }
                Section("שעות") {
                    ForEach($times) { $time in
                        DatePicker("שעה", selection: date($time.minute), displayedComponents: .hourAndMinute)
                    }
                    .onDelete { times.remove(atOffsets: $0) }
                    if times.count > 1 {
                        Button("הסרת השעה האחרונה", role: .destructive) { times.removeLast() }
                    }
                    if times.count < 8 {
                        Button {
                            times.append(Time(minute: ((times.last?.minute ?? 420) + 6 * 60) % 1440))
                        } label: { Label("הוספת שעה", systemImage: "plus.circle") }
                    }
                }
                Section("באילו ימים") {
                    ForEach(1...7, id: \.self) { day in
                        Toggle("יום \(days[day - 1])", isOn: Binding(
                            get: { weekdays.contains(day) },
                            set: { if $0 { weekdays.insert(day) } else { weekdays.remove(day) } }))
                        .tint(Color.amberInk)
                    }
                }
                if med != nil {
                    Section {
                        Button("מחיקת התרופה", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .navigationTitle(med == nil ? "תרופה חדשה" : "עריכת תרופה")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("ביטול") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("שמירה", action: save).bold().disabled(!valid)
                }
            }
            .confirmationDialog("למחוק את התרופה ואת הסימונים שלה?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("מחיקה", role: .destructive) {
                    if let med { store.delete(med) }
                    dismiss()
                }
                Button("ביטול", role: .cancel) {}
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            guard let med else { return }
            name = med.name
            amount = med.amount
            note = med.note
            times = med.times.sorted().map { Time(minute: $0) }
            weekdays = med.weekdays
        }
    }

    private func date(_ minute: Binding<Int>) -> Binding<Date> {
        let cal = Calendar.current
        return Binding(
            get: { cal.date(bySettingHour: minute.wrappedValue / 60, minute: minute.wrappedValue % 60, second: 0, of: Date()) ?? Date() },
            set: { minute.wrappedValue = cal.component(.hour, from: $0) * 60 + cal.component(.minute, from: $0) })
    }

    private func save() {
        var new = med ?? Med(name: "", times: [])
        new.name = trimmed
        new.amount = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        new.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        new.times = Array(Set(times.map(\.minute))).sorted()
        new.weekdays = weekdays
        store.upsert(new)
        dismiss()
        Task {
            await Reminders.shared.askPermission()
            store.refresh()
        }
    }
}

struct MedListView: View {
    @ObservedObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var editing: Med?

    var body: some View {
        NavigationStack {
            List {
                if store.meds.isEmpty { Text("עוד אין תרופות.") }
                ForEach(store.meds) { med in
                    Button { editing = med } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(med.name).font(.title3.bold()).foregroundStyle(Color.primary)
                            Text(med.times.map(Schedule.clock).joined(separator: ", ")
                                 + (med.weekdays.count == 7 ? " · כל יום" : med.weekdays.count == 1 ? " · יום אחד בשבוע" : " · \(med.weekdays.count) ימים בשבוע"))
                                .foregroundStyle(Color.soft)
                        }
                    }
                }
            }
            .navigationTitle("כל התרופות")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } } }
            .sheet(item: $editing) { EditMedView(store: store, med: $0) }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

struct AboutView: View {
    @ObservedObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Reminders.hideNamesKey) private var hideNames = false

    var body: some View {
        NavigationStack {
            Form {
                Section("התראות") {
                    Toggle("בלי שמות תרופות על המסך הנעול", isOn: $hideNames).tint(Color.amberInk)
                        .onChange(of: hideNames) { _, _ in store.refresh() }
                    Text("במצב שקט או במצב ריכוז ייתכן שלא תשמעו את ההתראה. אל תסמכו עליה כדבר יחיד.")
                }
                Section("פרטיות") {
                    Text("הרשימה והסימונים נשמרים בטלפון. האפליקציה לא שולחת שום דבר לשום שרת. אם הפעלתם גיבוי של אייפון, הרשימה נכללת בו.")
                }
                Section("לא ייעוץ רפואי") {
                    Text("האפליקציה לא בודקת תרופות, מנות או שילובים. כל שאלה כזאת לרופא או לרוקח.")
                }
                Section {
                    Text("מיזם הכלים של גילעד רחמים").bold()
                    Text("בחינם, בלי הגבלה, בלי הרשמה, בלי פרסומות. מיזם חסד, בלי כוונת רווח.")
                }
            }
            .navigationTitle("הגדרות ואודות")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("סגור") { dismiss() } } }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
