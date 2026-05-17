import SwiftUI

struct ProtectView: View {
    let viewModel: CleanerViewModel

    private let memories: [(id: String, title: String, subtitle: String, symbol: String)] = [
        ("vacation", "Trips & sunsets", "Never suggest removing travel highlights", "sun.max.fill"),
        ("family", "Family moments", "Protect people-centered memories", "person.3.fill"),
        ("pets", "Pets", "Keep joyful animal photos safe", "pawprint.fill"),
        ("documents", "Documents", "Avoid receipts, IDs, and records", "doc.text.fill")
    ]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                header
                accessCard
                if viewModel.isScanning {
                    SecureLoadingCardView(title: "Securing private scan", subtitle: "Checking protected categories without leaving your device")
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
                memoryRules
                promiseCard
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
        .animation(.snappy(duration: 0.24), value: viewModel.phase)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(AppPalette.actionGradient)
                        .shadow(color: AppPalette.acid.opacity(0.34), radius: 24, y: 12)
                    Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                        .font(.system(size: 32, weight: .black))
                        .foregroundStyle(AppPalette.ink)
                        .symbolEffect(.pulse, value: viewModel.pulseSeed)
                }
                .frame(width: 64, height: 64)

                Spacer()
                Text("Private AI")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.actionGradient, in: .capsule)
                    .shadow(color: AppPalette.acid.opacity(0.22), radius: 12, y: 6)
            }

            Text("Protect what matters")
                .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                .foregroundStyle(.white)
            Text("Memory Cleaner AI should feel trustworthy: no surprise deletion, clear review queues, and sensitive memories protected by default.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
        .padding(20)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.24))
                .frame(width: 190, height: 190)
                .blur(radius: 42)
                .offset(x: 68, y: -78)
        }
        .memoryCard(cornerRadius: 34)
    }

    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Photo access")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(.white)

            HStack(spacing: 12) {
                Image(systemName: viewModel.access.canRead ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.title2.weight(.black))
                    .foregroundStyle(viewModel.access.canRead ? AppPalette.acid : AppPalette.warning)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.065), in: .rect(cornerRadius: 17, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(AppPalette.brightStroke.opacity(0.45), lineWidth: 1)
                    }
                    .shadow(color: (viewModel.access.canRead ? AppPalette.acid : AppPalette.warning).opacity(0.18), radius: 12, y: 6)

                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.access.displayTitle)
                        .font(.headline.weight(.black))
                        .foregroundStyle(.white)
                    Text(viewModel.access.displayMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
            }

            Button {
                Task { await viewModel.startSmartScan() }
            } label: {
                Label(accessButtonTitle, systemImage: viewModel.isScanning ? "waveform.path.ecg" : "sparkles")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 27, style: .continuous)
                            .fill(.white.opacity(0.24))
                            .frame(height: 18)
                            .blur(radius: 8)
                            .padding(.horizontal, 14)
                    }
                    .shadow(color: AppPalette.acid.opacity(0.28), radius: 18, y: 10)
            }
            .buttonStyle(PremiumPressButtonStyle())
            .disabled(viewModel.isScanning)

            if viewModel.isScanning {
                scanStatusStrip
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 20
    }

    private var accessButtonTitle: String {
        if viewModel.isScanning { return "Scanning privately..." }
        return viewModel.access.canRead ? "Run private scan" : "Allow photo access"
    }

    private var scanStatusStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Refreshing access and scan results")
                    .font(.caption.weight(.black))
                    .foregroundStyle(.white.opacity(0.86))
                Spacer()
                Text(viewModel.scanProgress.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.acid)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.10))
                    Capsule()
                        .fill(AppPalette.actionGradient)
                        .frame(width: max(18, geometry.size.width * viewModel.scanProgress))
                        .loadingShimmer()
                        .shadow(color: AppPalette.acid.opacity(0.28), radius: 9)
                }
            }
            .frame(height: 9)
        }
        .padding(12)
        .premiumGlassControl(cornerRadius: 18)
    }

    private var memoryRules: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Protected categories")
                .font(.system(.title3, weight: .black).width(.compressed))
                .foregroundStyle(.white)

            ForEach(memories, id: \.id) { memory in
                Button {
                    withAnimation(.snappy) {
                        viewModel.toggleProtectedMemory(memory.id)
                    }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: memory.symbol)
                            .font(.headline.weight(.black))
                            .foregroundStyle(AppPalette.ink)
                            .frame(width: 46, height: 46)
                            .background(AppPalette.actionGradient, in: .rect(cornerRadius: 16, style: .continuous))
                            .shadow(color: AppPalette.acid.opacity(0.18), radius: 12, y: 6)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(memory.title)
                                .font(.headline.weight(.black))
                                .foregroundStyle(.white)
                            Text(memory.subtitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppPalette.mutedText)
                        }

                        Spacer()

                        Image(systemName: viewModel.protectedMemoryIDs.contains(memory.id) ? "checkmark.circle.fill" : "circle")
                            .font(.title3.weight(.black))
                            .foregroundStyle(viewModel.protectedMemoryIDs.contains(memory.id) ? AppPalette.acid : .white.opacity(0.42))
                            .symbolEffect(.pulse, value: viewModel.protectedMemoryIDs.contains(memory.id))
                    }
                    .padding(14)
                    .premiumGlassControl(cornerRadius: 24)
                }
                .buttonStyle(PremiumPressButtonStyle())
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 30)
    }

    private var promiseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Founder-grade trust layer", systemImage: "lock.rotation")
                .font(.headline.weight(.black))
                .foregroundStyle(.white)
            Text("This first version presents a realistic on-device cleanup workflow. A production release can connect these queues to full Photos deletion APIs, subscription limits, and deeper visual similarity scoring.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }
}
