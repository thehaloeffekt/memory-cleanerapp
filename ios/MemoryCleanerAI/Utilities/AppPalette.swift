import SwiftUI

enum AppPalette {
    static let ink = Color(red: 0.02, green: 0.025, blue: 0.045)
    static let void = Color(red: 0.005, green: 0.009, blue: 0.02)
    static let midnight = Color(red: 0.02, green: 0.055, blue: 0.18)
    static let deepTeal = Color(red: 0.01, green: 0.12, blue: 0.20)
    static let royalBlue = Color(red: 0.02, green: 0.18, blue: 0.72)
    static let electricBlue = Color(red: 0.02, green: 0.58, blue: 1.00)
    static let cyan = Color(red: 0.08, green: 0.82, blue: 1.00)
    static let electricMint = Color(red: 0.34, green: 0.98, blue: 0.98)
    static let emerald = Color(red: 0.00, green: 0.92, blue: 0.54)
    static let acid = Color(red: 0.96, green: 1.00, blue: 0.04)
    static let graphite = Color(red: 0.11, green: 0.12, blue: 0.14)
    static let carbon = Color(red: 0.055, green: 0.06, blue: 0.08)
    static let card = Color.white.opacity(0.095)
    static let elevatedCard = Color(red: 0.13, green: 0.14, blue: 0.16).opacity(0.92)
    static let stroke = Color.white.opacity(0.18)
    static let brightStroke = Color.white.opacity(0.34)
    static let mutedText = Color.white.opacity(0.68)
    static let dimText = Color.white.opacity(0.48)
    static let danger = Color(red: 1.00, green: 0.20, blue: 0.16)
    static let warning = Color(red: 1.00, green: 0.62, blue: 0.18)

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [electricBlue, royalBlue, midnight, void],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var actionGradient: LinearGradient {
        LinearGradient(
            colors: [acid, Color(red: 0.88, green: 1.00, blue: 0.12)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [.white.opacity(0.16), .white.opacity(0.06), .black.opacity(0.18)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
