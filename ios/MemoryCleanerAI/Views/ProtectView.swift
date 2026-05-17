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
            HStack {
                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 42, weight: .bold))
                    .foregroundStyle(AppPalette.electricMint)
                Spacer()
                Text("Private AI")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(AppPalette.electricMint, in: .capsule)
            }

            Text("Protect what matters")
                .font(.largeTitle.weight(.black))
                .foregroundStyle(.white)
            Text("Memory Cleaner AI should feel trustworthy: no surprise deletion, clear review queues, and sensitive memories protected by default.")
                .font(.subheadline)
                .foregroundStyle(AppPalette.mutedText)
        }
        .padding(20)
        .memoryCard(cornerRadius: 32)
    }

    private var accessCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Photo access")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)

            HStack(spacing: 12) {
                Image(systemName: viewModel.access.canRead ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(viewModel.access.canRead ? AppPalette.acid : .orange)

                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.access.displayTitle)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(viewModel.access.displayMessage)
                        .font(.caption)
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
                    .frame(height: 52)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppPalette.electricMint)
            .foregroundStyle(AppPalette.ink)
            .disabled(viewModel.isScanning)

            if viewModel.isScanning {
                scanStatusStrip
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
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
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.82))
                Spacer()
                Text(viewModel.scanProgress.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.electricMint)
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.10))
                    Capsule()
                        .fill(AppPalette.electricMint)
                        .frame(width: max(18, geometry.size.width * viewModel.scanProgress))
                        .loadingShimmer()
                }
            }
            .frame(height: 8)
        }
        .padding(12)
        .background(.white.opacity(0.06), in: .rect(cornerRadius: 18, style: .continuous))
    }

    private var memoryRules: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Protected categories")
                .font(.title3.weight(.black))
                .foregroundStyle(.white)

            ForEach(memories, id: \.id) { memory in
                Button {
                    withAnimation(.snappy) {
                        viewModel.toggleProtectedMemory(memory.id)
                    }
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: memory.symbol)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(AppPalette.electricMint)
                            .frame(width: 42, height: 42)
                            .background(.white.opacity(0.08), in: .rect(cornerRadius: 14, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(memory.title)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                            Text(memory.subtitle)
                                .font(.caption)
                                .foregroundStyle(AppPalette.mutedText)
                        }

                        Spacer()

                        Image(systemName: viewModel.protectedMemoryIDs.contains(memory.id) ? "checkmark.circle.fill" : "circle")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(viewModel.protectedMemoryIDs.contains(memory.id) ? AppPalette.acid : .white.opacity(0.46))
                    }
                    .padding(14)
                    .background(.white.opacity(0.06), in: .rect(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var promiseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Founder-grade trust layer", systemImage: "lock.rotation")
                .font(.headline.weight(.black))
                .foregroundStyle(.white)
            Text("This first version presents a realistic on-device cleanup workflow. A production release can connect these queues to full Photos deletion APIs, subscription limits, and deeper visual similarity scoring.")
                .font(.caption)
                .foregroundStyle(AppPalette.mutedText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .memoryCard(cornerRadius: 26)
    }
}
