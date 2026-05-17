import SwiftUI

struct StorageRingView: View {
    let progress: Double
    let lineWidth: CGFloat
    let size: CGFloat
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [AppPalette.acid.opacity(0.16), AppPalette.background.opacity(0.62), .clear],
                        center: .center,
                        startRadius: 4,
                        endRadius: size * 0.52
                    )
                )

            Circle()
                .stroke(AppPalette.divider.opacity(0.42), lineWidth: lineWidth)
                .overlay {
                    Circle()
                        .stroke(AppPalette.acid.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [3, 8]))
                        .padding(lineWidth * 1.35)
                }

            Circle()
                .trim(from: 0, to: max(0.03, min(1, progress)))
                .stroke(
                    AngularGradient(
                        colors: [AppPalette.acid, Color(red: 1.000, green: 0.918, blue: 0.360), AppPalette.yellowGlow, AppPalette.acid],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: AppPalette.acid.opacity(0.58), radius: 20)
                .shadow(color: AppPalette.yellowGlow.opacity(0.22), radius: 8)
                .animation(.spring(response: 0.56, dampingFraction: 0.86), value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Storage progress")
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}
