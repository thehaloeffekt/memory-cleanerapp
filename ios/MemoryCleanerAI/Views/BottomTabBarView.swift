import SwiftUI

struct BottomTabBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 8) {
            ForEach(CleanerTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        viewModel.selectTab(tab)
                    }
                } label: {
                    ViewThatFits(in: .horizontal) {
                        VStack(spacing: 5) {
                            Image(systemName: iconName(for: tab))
                                .font(.headline)
                            Text(title(for: tab))
                                .font(.caption2.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                        }

                        Image(systemName: iconName(for: tab))
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .padding(.vertical, 8)
                    .foregroundStyle(viewModel.selectedTab == tab ? AppPalette.ink : .white.opacity(0.70))
                    .background(
                        viewModel.selectedTab == tab ? AppPalette.electricMint : .white.opacity(0.06),
                        in: .rect(cornerRadius: 20, style: .continuous)
                    )
                }
                .buttonStyle(.plain)
                .disabled(viewModel.selectedTab == tab)
                .accessibilityLabel(title(for: tab))
                .accessibilityAddTraits(viewModel.selectedTab == tab ? .isSelected : [])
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
        case .profile:
            "Profile"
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
        case .profile:
            "person.crop.circle.fill"
        }
    }
}
