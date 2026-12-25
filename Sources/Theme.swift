import SwiftUI
import AudioToolbox
import UIKit

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { t in
            let v = t.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }

    static let amberInk = Color(light: 0x92400E, dark: 0xFBBF24)   // כפתורים וכותרות
    static let onAmber = Color(light: 0xFFFFFF, dark: 0x1F1300)
    static let amber = Color(light: 0xF59E0B, dark: 0xF59E0B)
    static let ice = Color(light: 0xEAF4FB, dark: 0x0C1821)         // רקע
    static let iceDeep = Color(light: 0xC7E2F4, dark: 0x1E3A4F)
    static let card = Color(light: 0xFFFFFF, dark: 0x152836)
    static let soft = Color(light: 0x3F5566, dark: 0xB8CCDB)        // טקסט משני
}

struct BigButton: ButtonStyle {
    var filled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.bold())
            .multilineTextAlignment(.center)
            .foregroundStyle(filled ? Color.onAmber : Color.amberInk)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 12)
            .background(filled ? Color.amberInk : Color.clear, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.amberInk, lineWidth: 2))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// הנקישה של תא שנסגר.
enum Click {
    static func play() {
        AudioServicesPlaySystemSound(1104)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }
}
