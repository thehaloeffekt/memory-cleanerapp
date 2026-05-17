import SwiftUI

struct HeaderBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 10) {
                logoMark

                VStack(alignment: .leading, spacing: 2) {
                    Text("Memory Cleaner AI")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .kerning(0.3)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Text(viewModel.access.displayTitle)
                        .font(.caption.weight(.black))
                        .foregroundStyle(AppPalette.acid)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button {
                withAnimation(.snappy(duration: 0.18)) {
                    viewModel.selectTab(.protect)
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "lock.shield.fill")
                    Text("Private")
                }
                .font(.caption.weight(.black))
                .foregroundStyle(.white)
                .frame(minHeight: 44)
                .padding(.horizontal, 14)
                .background(.white.opacity(0.10), in: .capsule)
                .overlay {
                    Capsule()
                        .stroke(AppPalette.brightStroke, lineWidth: 1)
                }
                .shadow(color: AppPalette.electricBlue.opacity(0.18), radius: 16, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open privacy controls")
        }
        .padding(.horizontal, UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private var logoMark: some View {
        ZStack {
            Circle()
                .fill(AppPalette.actionGradient)
                .shadow(color: AppPalette.acid.opacity(0.38), radius: 14, y: 8)
            Image(systemName: "sparkles")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.ink)
        }
        .frame(width: 42, height: 42)
        .accessibilityHidden(true)
    }
}
