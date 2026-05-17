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
            VStack(spacing: 18) {
                header
                accessCard
                memoryRules
                promiseCard
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 112)
        }
        .scrollIndicators(.hidden)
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
                Label(viewModel.access.canRead ? "Run private scan" : "Allow photo access", systemImage: "sparkles")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppPalette.electricMint)
            .foregroundStyle(AppPalette.ink)
        }
        .padding(18)
        .memoryCard(cornerRadius: 28)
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
