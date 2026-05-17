import SwiftUI

struct BottomTabBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 8) {
            ForEach(CleanerTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.snappy) {
                        viewModel.selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: iconName(for: tab))
                            .font(.headline)
                        Text(title(for: tab))
                            .font(.caption2.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(viewModel.selectedTab == tab ? AppPalette.ink : .white.opacity(0.70))
                    .background(
                        viewModel.selectedTab == tab ? AppPalette.electricMint : .white.opacity(0.06),
                        in: .rect(cornerRadius: 20, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(for: tab))
            }
        }
        .padding(7)
        .background(.black.opacity(0.22), in: .rect(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(AppPalette.stroke, lineWidth: 1)
        }
    }

    private func title(for tab: CleanerTab) -> String {
        switch tab {
        case .clean:
            "Clean"
        case .review:
            "Review"
        case .insights:
            "Insights"
        case .protect:
            "Protect"
        }
    }

    private func iconName(for tab: CleanerTab) -> String {
        switch tab {
        case .clean:
            "sparkles"
        case .review:
            "square.stack.3d.up.fill"
        case .insights:
            "chart.pie.fill"
        case .protect:
            "shield.lefthalf.filled"
        }
    }
}
