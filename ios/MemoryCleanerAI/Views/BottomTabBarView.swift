import SwiftUI

struct BottomTabBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 7) {
            ForEach(CleanerTab.allCases, id: \.self) { tab in
                let isSelected = viewModel.selectedTab == tab

                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        viewModel.selectTab(tab)
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: iconName(for: tab))
                            .font(.system(.headline, weight: .black))
                            .symbolVariant(isSelected ? .fill : .none)
                            .symbolEffect(.bounce, value: isSelected)
                        Text(title(for: tab))
                            .font(.system(.caption2, weight: .black).width(.condensed))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 48)
                    .padding(.vertical, 6)
                    .foregroundStyle(isSelected ? AppPalette.ink : .white.opacity(0.72))
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(AppPalette.actionGradient)
                                .shadow(color: AppPalette.acid.opacity(0.34), radius: 18, y: 10)
                        } else {
                            Capsule(style: .continuous)
                                .fill(.white.opacity(0.045))
                        }
                    }
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(isSelected ? .white.opacity(0.35) : .white.opacity(0.08), lineWidth: 1)
                    }
                    .scaleEffect(isSelected ? 1.02 : 1.0)
                }
                .buttonStyle(.plain)
                .disabled(isSelected)
                .accessibilityLabel(title(for: tab))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(7)
        .background(.black.opacity(0.22), in: .rect(cornerRadius: 30, style: .continuous))
        .liquidNavigationSurface(cornerRadius: 30)
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.30), .white.opacity(0.08), AppPalette.electricBlue.opacity(0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .shadow(color: .black.opacity(0.36), radius: 24, y: 14)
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
