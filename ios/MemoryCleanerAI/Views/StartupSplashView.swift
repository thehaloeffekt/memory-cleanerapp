import SwiftUI

struct StartupSplashView: View {
    @State private var isAnimating: Bool = false
    @State private var loadingIndex: Int = 0

    private let loadingMessages: [String] = [
        "Preparing smart cleanup…",
        "Scanning your library…",
        "Optimizing your device…",
        "Finding space to free up…"
    ]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.void, AppPalette.background, AppPalette.deepBackground, AppPalette.void],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(AppPalette.acid.opacity(isAnimating ? 0.24 : 0.10))
                .frame(width: 270, height: 270)
                .blur(radius: 54)
                .scaleEffect(isAnimating ? 1.14 : 0.88)
                .offset(y: -32)

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .trim(from: 0.08, to: 0.78)
                            .stroke(
                                AppPalette.acid.opacity(index == 0 ? 0.92 : 0.22),
                                style: StrokeStyle(lineWidth: index == 0 ? 3 : 1.4, lineCap: .round)
                            )
                            .frame(width: 146 + CGFloat(index * 24), height: 146 + CGFloat(index * 24))
                            .rotationEffect(.degrees(isAnimating ? 360 + Double(index * 50) : Double(index * -45)))
                            .animation(.linear(duration: 2.2 + Double(index) * 0.35).repeatForever(autoreverses: false), value: isAnimating)
                    }

                    logoMark
                        .scaleEffect(isAnimating ? 1.0 : 0.86)
                        .shadow(color: AppPalette.acid.opacity(0.58), radius: isAnimating ? 30 : 12)
                }
                .frame(height: 220)

                VStack(spacing: 12) {
                    Text("Memory Cleaner AI")
                        .font(.system(size: 34, weight: .black, design: .rounded).width(.compressed))
                        .foregroundStyle(AppPalette.primaryText)
                        .shadow(color: .black.opacity(0.6), radius: 16, y: 10)

                    Text(loadingMessages[loadingIndex])
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppPalette.mutedText)
                        .contentTransition(.opacity)

                    AnimatedScanLineView(height: 7)
                        .frame(width: 190)
                        .padding(.top, 8)
                }

                Spacer()

                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                    Text("Nothing is deleted automatically")
                }
                .font(.caption.weight(.black))
                .foregroundStyle(AppPalette.acid.opacity(0.90))
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .premiumGlassControl(cornerRadius: 22)
                .padding(.bottom, 34)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            isAnimating = true
            Task { await rotateMessages() }
        }
    }

    private var logoMark: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(AppPalette.actionGradient)
                .frame(width: 104, height: 104)
                .overlay {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .stroke(AppPalette.primaryText.opacity(0.32), lineWidth: 1.2)
                }

            VStack(spacing: 4) {
                HStack(spacing: 5) {
                    Text("A")
                    Text("I")
                }
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(AppPalette.ink)

                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppPalette.ink)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppPalette.deepBackground)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(AppPalette.primaryText)
                }
                .frame(width: 48, height: 15)
            }
        }
        .accessibilityLabel("Memory Cleaner AI")
    }

    private func rotateMessages() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(720))
            await MainActor.run {
                withAnimation(.smooth(duration: 0.28)) {
                    loadingIndex = (loadingIndex + 1) % loadingMessages.count
                }
            }
        }
    }
}

#Preview {
    StartupSplashView()
}
