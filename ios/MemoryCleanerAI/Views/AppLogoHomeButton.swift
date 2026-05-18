import SwiftUI

struct AppLogoHomeButton: View {
    let action: () -> Void
    var size: CGFloat = 44
    var cornerRadius: CGFloat = 16

    var body: some View {
        Button(action: action) {
            Color.clear
                .frame(width: size, height: size)
                .background(
                    LinearGradient(
                        colors: [AppPalette.elevatedBase.opacity(0.94), AppPalette.cardBase.opacity(0.84), AppPalette.acid.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: .rect(cornerRadius: cornerRadius, style: .continuous)
                )
                .overlay {
                    Image("MemoryCleanerLogo")
                        .resizable()
                        .scaledToFit()
                        .padding(size * 0.10)
                        .allowsHitTesting(false)
                }
                .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(AppPalette.brightStroke, lineWidth: 1)
                }
                .shadow(color: AppPalette.acid.opacity(0.22), radius: 16, y: 8)
                .contentShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        }
        .buttonStyle(AppLogoPressButtonStyle(cornerRadius: cornerRadius))
        .accessibilityLabel("Go to Clean home screen")
        .accessibilityAddTraits(.isButton)
    }
}

private struct AppLogoPressButtonStyle: ButtonStyle {
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(configuration.isPressed ? AppPalette.acid.opacity(0.56) : .clear, lineWidth: 1.4)
                    .blur(radius: configuration.isPressed ? 0.4 : 0)
                    .allowsHitTesting(false)
            }
            .shadow(color: configuration.isPressed ? AppPalette.acid.opacity(0.38) : .clear, radius: 20, y: 8)
            .animation(.spring(response: 0.20, dampingFraction: 0.84), value: configuration.isPressed)
    }
}
