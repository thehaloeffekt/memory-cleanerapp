import SwiftUI

struct BottomTabBarView: View {
    let viewModel: CleanerViewModel

    var body: some View {
        HStack(spacing: 6) {
            ForEach(CleanerTab.allCases, id: \.self) { tab in
                let isSelected = viewModel.selectedTab == tab

                Button {
                    withAnimation(.snappy(duration: 0.18)) {
                        viewModel.selectTab(tab)
                    }
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: iconName(for: tab))
                            .font(.system(.headline, weight: .bold))
                            .symbolVariant(isSelected ? .fill : .none)
                            .symbolEffect(.pulse, value: isSelected)
                        Text(title(for: tab))
                            .font(.system(.caption2, weight: .bold).width(.condensed))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .padding(.vertical, 6)
                    .foregroundStyle(isSelected ? AppPalette.ink : .white.opacity(0.58))
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(AppPalette.actionGradient)
                                .shadow(color: AppPalette.acid.opacity(0.40), radius: 20, y: 10)
                                .overlay(alignment: .topLeading) {
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .fill(.white.opacity(0.24))
                                        .frame(height: 16)
                                        .blur(radius: 8)
                                        .padding(.horizontal, 7)
                                }
                        } else {
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .fill(.white.opacity(0.025))
                        }
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(isSelected ? .white.opacity(0.36) : .white.opacity(0.07), lineWidth: 1)
                    }
                    .scaleEffect(isSelected ? 1.025 : 1.0)
                    .offset(y: isSelected ? -2 : 0)
                    .animation(.smooth(duration: 0.18), value: isSelected)
                }
                .buttonStyle(PremiumPressButtonStyle())
                .disabled(isSelected)
                .accessibilityLabel(title(for: tab))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(8)
        .background(.black.opacity(0.34), in: .rect(cornerRadius: 34, style: .continuous))
        .liquidNavigationSurface(cornerRadius: 34)
        .overlay {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(0.22), .white.opacity(0.055), AppPalette.acid.opacity(0.24)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .shadow(color: .black.opacity(0.52), radius: 26, y: 16)
        .shadow(color: AppPalette.acid.opacity(0.07), radius: 24, y: -2)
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
