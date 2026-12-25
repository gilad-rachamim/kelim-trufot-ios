import SwiftUI

/// קופסת תרופות שבועית: תא לכל יום. תא נסגר כשכל המנות של אותו יום סומנו.
struct PillBox: View {
    @ObservedObject var store: Store
    let now: Date
    let open: (Date) -> Void

    private let letters = ["א", "ב", "ג", "ד", "ה", "ו", "ש"]
    private let names = ["ראשון", "שני", "שלישי", "רביעי", "חמישי", "שישי", "שבת"]

    private var week: [Date] {
        let cal = store.calendar
        let today = cal.startOfDay(for: now)
        let back = cal.component(.weekday, from: today) - 1
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0 - back, to: today) }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(week.enumerated()), id: \.element) { index, date in
                cell(index, date)
            }
        }
        .padding(8)
        .background(Color.iceDeep, in: RoundedRectangle(cornerRadius: 18))
        // התאים צרים; הגודל המלא נשאר ברשימה שמתחת וב-VoiceOver
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func cell(_ index: Int, _ date: Date) -> some View {
        let cal = store.calendar
        let isToday = cal.isDate(date, inSameDayAs: now)
        let future = date > now
        let doses = store.doses(on: date)
        let left = doses.filter { !store.isTaken($0) }.count
        let done = !doses.isEmpty && left == 0
        let lidOpen = !done && !doses.isEmpty && !future
        let state = doses.isEmpty ? "אין מנות" : done ? "כל המנות סומנו"
            : future ? (doses.count == 1 ? "מנה אחת מתוכננת" : "\(doses.count) מנות מתוכננות")
            : left == 1 ? "מנה אחת לא סומנה" : "\(left) מנות לא סומנו"
        return Button { open(date) } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .top) {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Color.card)
                    // הגלולות שעוד בתא
                    VStack(spacing: 3) {
                        ForEach(0..<min(left, 3), id: \.self) { _ in
                            Capsule().fill(Color.amber).frame(width: 18, height: 8)
                        }
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 6)
                    .opacity(lidOpen ? 1 : 0)
                    // המכסה: פתוח הוא רק פס מורם, סגור מכסה את כל התא
                    RoundedRectangle(cornerRadius: 9)
                        .fill(done ? Color.amber : Color.iceDeep)
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.amberInk, lineWidth: 1.5))
                        .frame(height: lidOpen ? 9 : 58)
                        .offset(y: lidOpen ? -12 : 0)
                        .rotationEffect(.degrees(lidOpen ? -10 : 0))
                    if done {
                        Image(systemName: "checkmark").font(.headline.bold()).foregroundStyle(.black)
                            .frame(maxHeight: .infinity)
                    }
                }
                .frame(height: 58)
                .opacity(future ? 0.55 : 1)
                .animation(.spring(response: 0.25, dampingFraction: 0.55), value: done)
                Text(letters[index])
                    .font(.headline.weight(isToday ? .heavy : .regular))
                    .foregroundStyle(isToday ? Color.onAmber : Color.primary)
                    .frame(minWidth: 28, minHeight: 28)
                    .background(isToday ? Color.amberInk : Color.clear, in: Circle())
            }
            .padding(.top, 12)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(isToday ? "היום, " : "")יום \(names[index]): \(state)")
        .accessibilityIdentifier("day-\(index)")
    }
}
