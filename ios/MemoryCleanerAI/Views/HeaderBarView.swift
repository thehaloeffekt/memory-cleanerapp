import SwiftUI

struct HeaderBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 12) {
                logoMark

                VStack(alignment: .leading, spacing: 2) {
                    Text("Memory Cleaner AI")
                        .font(.system(.title3, weight: .black).width(.compressed))
                        .kerning(0.15)
                        .foregroundStyle(AppPalette.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Text(viewModel.access.displayTitle)
                        .font(.caption.weight(.bold))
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
                .foregroundStyle(AppPalette.acid)
                .frame(minHeight: 44)
                .padding(.horizontal, 14)
                .background(AppPalette.elevatedBase.opacity(0.70), in: .capsule)
                .background(.ultraThinMaterial, in: .capsule)
                .overlay {
                    Capsule()
                        .stroke(AppPalette.brightStroke, lineWidth: 1)
                }
                .shadow(color: AppPalette.acid.opacity(0.18), radius: 16, y: 8)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .accessibilityLabel("Open privacy controls")
        }
        .padding(.horizontal, UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private var logoMark: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppPalette.elevatedBase.opacity(0.94), AppPalette.cardBase.opacity(0.78), AppPalette.acid.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(AppPalette.brightStroke, lineWidth: 1)
                }
                .shadow(color: AppPalette.acid.opacity(0.20), radius: 16, y: 8)

            VStack(spacing: 1) {
                HStack(spacing: 2) {
                    Text("A")
                    Text("I")
                }
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(AppPalette.primaryText)

                HStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(AppPalette.primaryText)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(AppPalette.graphite)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(AppPalette.acid)
                }
                .frame(width: 25, height: 10)
            }
            .shadow(color: AppPalette.acid.opacity(0.55), radius: 9)
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }
}
