import SwiftUI

enum AppPalette {
    static let ink = Color(red: 0.020, green: 0.020, blue: 0.020)
    static let void = Color(red: 0.000, green: 0.000, blue: 0.000)
    static let background = Color(red: 0.020, green: 0.020, blue: 0.020)
    static let deepBackground = Color(red: 0.039, green: 0.039, blue: 0.035)
    static let secondaryBackground = Color(red: 0.067, green: 0.067, blue: 0.063)
    static let cardBase = Color(red: 0.090, green: 0.090, blue: 0.086)
    static let elevatedBase = Color(red: 0.106, green: 0.106, blue: 0.094)
    static let border = Color(red: 0.176, green: 0.180, blue: 0.180)
    static let divider = Color(red: 0.188, green: 0.188, blue: 0.188)
    static let strongDivider = Color(red: 0.239, green: 0.247, blue: 0.251)
    static let acid = Color(red: 0.980, green: 0.843, blue: 0.176)
    static let yellowGlow = Color(red: 0.643, green: 0.572, blue: 0.133)
    static let amberShadow = Color(red: 0.392, green: 0.349, blue: 0.090)
    static let primaryText = Color(red: 0.961, green: 0.961, blue: 0.961)
    static let secondaryText = Color(red: 0.678, green: 0.667, blue: 0.667)
    static let mutedIcon = Color(red: 0.541, green: 0.541, blue: 0.545)
    static let disabledIcon = Color(red: 0.310, green: 0.310, blue: 0.310)
    static let midnight = deepBackground
    static let deepTeal = secondaryBackground
    static let royalBlue = amberShadow
    static let electricBlue = acid
    static let cyan = Color(red: 0.894, green: 0.765, blue: 0.188)
    static let electricMint = Color(red: 0.910, green: 0.875, blue: 0.620)
    static let emerald = acid
    static let graphite = cardBase
    static let carbon = deepBackground
    static let card = cardBase.opacity(0.96)
    static let elevatedCard = elevatedBase.opacity(0.98)
    static let stroke = border.opacity(0.82)
    static let brightStroke = acid.opacity(0.34)
    static let mutedText = secondaryText
    static let dimText = mutedIcon
    static let danger = Color(red: 0.94, green: 0.20, blue: 0.16)
    static let warning = Color(red: 0.980, green: 0.843, blue: 0.176)
    static let success = acid

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [secondaryBackground, background, void, deepBackground],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var actionGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 1.000, green: 0.904, blue: 0.290), acid, Color(red: 0.843, green: 0.675, blue: 0.090)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [elevatedBase.opacity(0.98), cardBase.opacity(0.96), background.opacity(0.98)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var subtleGoldGradient: LinearGradient {
        LinearGradient(
            colors: [acid.opacity(0.18), elevatedBase.opacity(0.86), background.opacity(0.92)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
