import SwiftUI

struct GuideView: View {
    let done: () -> Void
    @State private var page = 0

    private let pages: [(symbol: String, title: String, text: String)] = [
        ("pills.fill", "הקופסה השבועית שלכם", "מוסיפים תרופה ושעה. כל יום מקבל תא בקופסה, וביום רואים מה נשאר: בוקר, צהריים, ערב ולילה."),
        ("checkmark.circle.fill", "לוחצים \"לקחתי\"", "אחרי שלקחתם, לוחצים. כשכל המנות של היום סומנו, התא נסגר בנקישה."),
        ("bell.badge.fill", "תזכורת בשעה", "כשתשמרו תרופה ראשונה, אייפון ישאל אם לאשר התראות. על ההתראה יש \"לקחתי\" ו\"דחה\". הכול נשאר בטלפון, וזה לא ייעוץ רפואי.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("דלג", action: done).font(.title3).frame(minWidth: 60, minHeight: 44)
            }
            .padding(.horizontal)
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    ScrollView {
                        VStack(spacing: 20) {
                            Image(systemName: pages[i].symbol).font(.system(size: 72))
                                .foregroundStyle(Color.amberInk).accessibilityHidden(true)
                            Text(pages[i].title).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                            Text(pages[i].text).font(.title3)
                            if i == pages.count - 1 {
                                Text("מיזם הכלים של גילעד רחמים").font(.footnote).foregroundStyle(Color.soft)
                            }
                        }
                        .multilineTextAlignment(.center)
                        .padding(24)
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            Button(page == pages.count - 1 ? "מתחילים" : "הבא") {
                if page == pages.count - 1 { done() } else { withAnimation { page += 1 } }
            }
            .buttonStyle(BigButton())
            .padding()
        }
        .background(Color.ice.ignoresSafeArea())
    }
}
