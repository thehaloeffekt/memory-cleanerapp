import SwiftUI

struct PremiumPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .brightness(configuration.isPressed ? 0.035 : 0)
            .shadow(color: configuration.isPressed ? AppPalette.acid.opacity(0.16) : .clear, radius: 18, y: 8)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: configuration.isPressed)
    }
}
