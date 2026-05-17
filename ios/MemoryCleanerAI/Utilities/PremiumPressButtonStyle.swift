import SwiftUI

struct PremiumPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .brightness(configuration.isPressed ? 0.045 : 0)
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(configuration.isPressed ? AppPalette.acid.opacity(0.22) : .clear, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .shadow(color: configuration.isPressed ? AppPalette.acid.opacity(0.18) : .clear, radius: 18, y: 8)
            .animation(.spring(response: 0.20, dampingFraction: 0.82), value: configuration.isPressed)
    }
}
