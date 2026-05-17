import SwiftUI

struct SecureLoadingCardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let subtitle: String
    @State private var isGlowing: Bool = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "lock.shield.fill")
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.ink)
                .frame(width: 52, height: 52)
                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 18, style: .continuous))
                .shadow(color: AppPalette.acid.opacity(isGlowing ? 0.42 : 0.16), radius: isGlowing ? 20 : 10, y: 8)
                .scaleEffect(isGlowing ? 1.035 : 1)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text(subtitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                AnimatedScanLineView(height: 7)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
                isGlowing = true
            }
        }
        .accessibilityLabel(title)
        .accessibilityValue("Loading")
    }
}
