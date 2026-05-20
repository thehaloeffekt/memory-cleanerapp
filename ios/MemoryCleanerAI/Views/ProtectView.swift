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
                protectionSummaryCard
                deletionSafetyCard
                compressionSafetyCard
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
                .foregroundStyle(AppPalette.primaryText)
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
                .foregroundStyle(AppPalette.primaryText)

            HStack(spacing: 12) {
                Image(systemName: viewModel.access.canRead ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.title2.weight(.black))
                    .foregroundStyle(viewModel.access.canRead ? AppPalette.acid : AppPalette.warning)
                    .frame(width: 48, height: 48)
                    .background(AppPalette.elevatedBase.opacity(0.72), in: .rect(cornerRadius: 17, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .stroke(AppPalette.brightStroke.opacity(0.45), lineWidth: 1)
                    }
                    .shadow(color: (viewModel.access.canRead ? AppPalette.acid : AppPalette.warning).opacity(0.18), radius: 12, y: 6)

                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.access.displayTitle)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Text(viewModel.access.displayMessage)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(AppPalette.mutedText)
                }
                Spacer()
            }

            Button {
                viewModel.startScanFromUserAction()
            } label: {
                Label(accessButtonTitle, systemImage: viewModel.isScanning ? "waveform.path.ecg" : "sparkles")
                    .font(.headline.weight(.black))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .foregroundStyle(AppPalette.ink)
                    .background(AppPalette.actionGradient, in: .rect(cornerRadius: 27, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 27, style: .continuous)
                            .fill(AppPalette.primaryText.opacity(0.16))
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
        if viewModel.isScanning { return "Scanning privately…" }
        return viewModel.access.canRead ? "Run private scan" : "Allow photo access"
    }

    private var scanStatusStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(viewModel.isScanWarmupActive ? "Preparing private scan" : "Refreshing access and scan results")
                    .font(.caption.weight(.black))
                    .foregroundStyle(AppPalette.primaryText.opacity(0.86))
                Spacer()
                Text(viewModel.displayScanProgress.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.weight(.black))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.acid)
                    .contentTransition(.numericText())
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(AppPalette.divider.opacity(0.44))
                    Capsule()
                        .fill(AppPalette.actionGradient)
                        .frame(width: max(18, geometry.size.width * viewModel.displayScanProgress))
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
                .foregroundStyle(AppPalette.primaryText)

            ForEach(memories, id: \.id) { memory in
                let isProtected = viewModel.protectedMemoryIDs.contains(memory.id)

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
                                .foregroundStyle(AppPalette.primaryText)
                            Text(memory.subtitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppPalette.mutedText)
                        }

                        Spacer(minLength: 8)

                        VStack(spacing: 7) {
                            Image(systemName: isProtected ? "checkmark.circle.fill" : "circle")
                                .font(.title3.weight(.black))
                                .foregroundStyle(isProtected ? AppPalette.acid : AppPalette.disabledIcon)
                                .symbolEffect(.pulse, value: isProtected)

                            protectionStatePill(isProtected: isProtected)
                        }
                        .frame(minWidth: 92)
                        .accessibilityLabel(isProtected ? "Protected" : "Not Protected")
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

    private func protectionStatePill(isProtected: Bool) -> some View {
        Text(isProtected ? "Protected" : "Not Protected")
            .font(.system(size: 10, weight: .black, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundStyle(isProtected ? AppPalette.ink : AppPalette.primaryText)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background {
                Capsule(style: .continuous)
                    .fill(isProtected ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.danger, Color(red: 0.62, green: 0.06, blue: 0.04)], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay {
                Capsule(style: .continuous)
                    .stroke(isProtected ? AppPalette.primaryText.opacity(0.18) : AppPalette.danger.opacity(0.42), lineWidth: 1)
            }
            .shadow(color: (isProtected ? AppPalette.acid : AppPalette.danger).opacity(0.22), radius: 9, y: 5)
    }

    private var protectionSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Protection Summary", systemImage: "shield.checkered")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)

            Text(protectionSummaryText)
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 10)], spacing: 10) {
                protectionMetricPill(title: "Protected", value: protectedCategoryCount.compactCountFormatted, isProtected: true)
                protectionMetricPill(title: "Not Protected", value: unprotectedCategoryCount.compactCountFormatted, isProtected: false)
                protectionMetricPill(title: "Mode", value: "Manual", isProtected: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(alignment: .topTrailing) {
            Circle()
                .fill(AppPalette.acid.opacity(0.14))
                .frame(width: 126, height: 126)
                .blur(radius: 30)
                .offset(x: 50, y: -48)
        }
        .memoryCard(cornerRadius: 28)
    }

    private func protectionMetricPill(title: String, value: String, isProtected: Bool) -> some View {
        VStack(spacing: 5) {
            Text(value)
                .font(.system(.headline, weight: .black).width(.condensed))
                .foregroundStyle(isProtected ? AppPalette.acid : AppPalette.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(AppPalette.mutedText)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 11)
        .padding(.horizontal, 8)
        .background(AppPalette.elevatedBase.opacity(0.58), in: .rect(cornerRadius: 17, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke((isProtected ? AppPalette.acid : AppPalette.danger).opacity(0.28), lineWidth: 1)
        }
    }

    private var protectedCategoryCount: Int {
        memories.filter { viewModel.protectedMemoryIDs.contains($0.id) }.count
    }

    private var unprotectedCategoryCount: Int {
        max(0, memories.count - protectedCategoryCount)
    }

    private var protectionSummaryText: String {
        if protectedCategoryCount == memories.count {
            return "All protected categories are active. These memories stay out of cleanup recommendations during scans."
        }
        if protectedCategoryCount == 0 {
            return "No custom categories are protected right now. Turn on any category you want excluded from cleanup suggestions."
        }
        return "\(protectedCategoryCount.compactCountFormatted) categories are protected and \(unprotectedCategoryCount.compactCountFormatted) are still available for normal review suggestions."
    }

    private var deletionSafetyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Deletion Safety", systemImage: "trash.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            Text("Photos and videos deleted through Memory Cleaner AI are sent to Apple Photos Recently Deleted when supported. You can recover them there for a limited time before permanent deletion.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
            Text("Storage may not fully update until Apple Photos refreshes or Recently Deleted is emptied.")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var compressionSafetyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Compression Safety", systemImage: "arrow.down.forward.video.fill")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            Text("Compressed videos are smaller copies. If you delete the original, the original quality cannot be restored unless the original is still available in Recently Deleted, iCloud, or another backup.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
            Text("Memory Cleaner AI never deletes originals automatically after compression.")
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }

    private var promiseCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Founder-grade trust layer", systemImage: "lock.rotation")
                .font(.headline.weight(.black))
                .foregroundStyle(AppPalette.primaryText)
            Text("This version keeps cleanup decisions user-controlled with clear warnings before deletion, safe video compression choices, and follow-up review for videos compressed by the app.")
                .font(.caption.weight(.medium))
                .foregroundStyle(AppPalette.mutedText)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .memoryCard(cornerRadius: 28)
    }
}
