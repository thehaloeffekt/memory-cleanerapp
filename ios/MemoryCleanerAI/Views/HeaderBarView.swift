import SwiftUI

struct HeaderBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Memory Cleaner AI")
                    .font(.title2.weight(.black))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)

                Text(viewModel.access.displayTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppPalette.electricMint)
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
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(.white.opacity(0.10), in: .capsule)
                .overlay {
                    Capsule().stroke(AppPalette.stroke, lineWidth: 1)
                }
            }
            .accessibilityLabel("Open privacy controls")
        }
        .padding(.horizontal, UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }
}
