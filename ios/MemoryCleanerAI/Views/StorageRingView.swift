import SwiftUI

struct StorageRingView: View {
    let progress: Double
    let lineWidth: CGFloat
    let size: CGFloat
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.10), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.03, min(1, progress)))
                .stroke(
                    AngularGradient(
                        colors: [tint, AppPalette.cyan, AppPalette.acid, tint],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: tint.opacity(0.40), radius: 18)
                .animation(.spring(response: 0.7, dampingFraction: 0.82), value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Storage progress")
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}
