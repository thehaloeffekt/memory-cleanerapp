import SwiftUI

struct HeaderBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 14) {
            HStack(spacing: 12) {
                AppLogoHomeButton {
                    withAnimation(.snappy(duration: 0.22)) {
                        viewModel.goToCleanHome()
                    }
                }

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
}
