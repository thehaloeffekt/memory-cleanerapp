import SwiftUI

enum AppPalette {
    static let ink = Color(red: 0.015, green: 0.014, blue: 0.010)
    static let void = Color(red: 0.000, green: 0.000, blue: 0.000)
    static let midnight = Color(red: 0.045, green: 0.043, blue: 0.035)
    static let deepTeal = Color(red: 0.075, green: 0.070, blue: 0.050)
    static let royalBlue = Color(red: 0.42, green: 0.32, blue: 0.04)
    static let electricBlue = Color(red: 1.00, green: 0.84, blue: 0.04)
    static let cyan = Color(red: 1.00, green: 0.74, blue: 0.02)
    static let electricMint = Color(red: 1.00, green: 0.96, blue: 0.74)
    static let emerald = Color(red: 0.30, green: 0.92, blue: 0.38)
    static let acid = Color(red: 1.00, green: 0.88, blue: 0.08)
    static let graphite = Color(red: 0.10, green: 0.10, blue: 0.085)
    static let carbon = Color(red: 0.035, green: 0.034, blue: 0.028)
    static let card = Color.white.opacity(0.075)
    static let elevatedCard = Color(red: 0.12, green: 0.11, blue: 0.09).opacity(0.94)
    static let stroke = Color.white.opacity(0.12)
    static let brightStroke = Color(red: 1.00, green: 0.90, blue: 0.18).opacity(0.38)
    static let mutedText = Color.white.opacity(0.64)
    static let dimText = Color.white.opacity(0.42)
    static let danger = Color(red: 1.00, green: 0.28, blue: 0.12)
    static let warning = Color(red: 1.00, green: 0.62, blue: 0.10)
    static let success = Color(red: 0.38, green: 0.96, blue: 0.50)

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.18, green: 0.15, blue: 0.06), carbon, void, Color(red: 0.08, green: 0.065, blue: 0.035)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var actionGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 1.00, green: 0.93, blue: 0.24), Color(red: 1.00, green: 0.78, blue: 0.02), Color(red: 0.92, green: 0.62, blue: 0.00)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [Color.white.opacity(0.105), Color.white.opacity(0.050), Color.black.opacity(0.34)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var subtleGoldGradient: LinearGradient {
        LinearGradient(
            colors: [acid.opacity(0.22), Color.white.opacity(0.055), Color.black.opacity(0.20)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
