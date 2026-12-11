import SwiftUI

/// Tactical minimalist dark palette inspired by USMC heritage:
/// Matte charcoal surfaces, olive drab operational tones, scarlet & gold accents.
public enum TacticalTheme {
    // Surfaces
    public static let background = Color(hex: "0E100F")
    public static let surface = Color(hex: "161A18")
    public static let surfaceElevated = Color(hex: "1E2320")
    public static let border = Color(hex: "2B322E")

    // Brand & USMC Accents
    public static let scarlet = Color(hex: "A6192E")
    public static let gold = Color(hex: "C9A227")
    public static let olive = Color(hex: "6B7F47")
    public static let oliveMuted = Color(hex: "3D492A")

    // Semantic Status
    public static let readyGreen = Color(hex: "4CAF7D")
    public static let cautionAmber = Color(hex: "E09F3E")
    public static let alertRed = Color(hex: "D64550")

    // Typography
    public static let textPrimary = Color(hex: "F2F4F2")
    public static let textSecondary = Color(hex: "9CA69F")
    public static let textMuted = Color(hex: "66706A")

    public static func readinessColor(for score: Int) -> Color {
        switch score {
        case 80...100: return readyGreen
        case 55...79: return cautionAmber
        default: return alertRed
        }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (20, 24, 22)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

public struct TacticalCardModifier: ViewModifier {
    var borderColor: Color = TacticalTheme.border
    public func body(content: Content) -> some View {
        content
            .padding(16)
            .background(TacticalTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
    }
}

public extension View {
    func tacticalCard(borderColor: Color = TacticalTheme.border) -> some View {
        modifier(TacticalCardModifier(borderColor: borderColor))
    }
}
