import SwiftUI

struct PermissionOnboardingView: View {
    let photoAccess: PhotoLibraryAccess
    let contactAccess: ContactAccess
    let onContinue: () -> Void
    let onSkip: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [AppPalette.void, AppPalette.background, AppPalette.deepBackground, AppPalette.void],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(AppPalette.acid.opacity(0.20))
                .frame(width: 260, height: 260)
                .blur(radius: 54)
                .offset(x: 120, y: -220)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hero

                    VStack(spacing: 14) {
                        permissionCard(
                            icon: "photo.stack.fill",
                            title: "Photos & Videos",
                            status: photoAccess.displayTitle,
                            message: "Used to find exact duplicates, similar photos, screenshots, blurry photos, and large videos.",
                            isConnected: photoAccess.canRead
                        )

                        permissionCard(
                            icon: "person.2.fill",
                            title: "Contacts",
                            status: contactAccess.displayTitle,
                            message: "Used to find duplicate contacts and help you merge them safely.",
                            isConnected: contactAccess.canRead
                        )
                    }

                    safetyNote

                    VStack(spacing: 12) {
                        Button(action: onContinue) {
                            Label("Continue", systemImage: "sparkles")
                                .font(.headline.weight(.black))
                                .frame(maxWidth: .infinity)
                                .frame(height: 58)
                                .foregroundStyle(AppPalette.ink)
                                .background(AppPalette.actionGradient, in: .rect(cornerRadius: 29, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 29, style: .continuous)
                                        .stroke(AppPalette.primaryText.opacity(0.28), lineWidth: 1)
                                }
                                .shadow(color: AppPalette.acid.opacity(0.34), radius: 24, y: 14)
                        }
                        .buttonStyle(PremiumPressButtonStyle())

                        Button(action: onSkip) {
                            Text("Not now")
                                .font(.subheadline.weight(.black))
                                .foregroundStyle(AppPalette.mutedText)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 46)
                        }
                        .buttonStyle(PremiumPressButtonStyle())
                    }
                    .padding(.top, 4)
                }
                .padding(.horizontal, horizontalPadding)
                .padding(.top, 72)
                .padding(.bottom, 38)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(AppPalette.actionGradient)
                    .frame(width: 76, height: 76)
                    .shadow(color: AppPalette.acid.opacity(0.40), radius: 24, y: 14)

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 32, weight: .black))
                    .foregroundStyle(AppPalette.ink)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Connect Your Library")
                    .font(.system(size: 42, weight: .black, design: .rounded).width(.compressed))
                    .foregroundStyle(AppPalette.primaryText)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                Text("Memory Cleaner AI needs access to your photos, videos, and contacts to find duplicates, similar photos, screenshots, blurry photos, large videos, and duplicate contacts.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(3)
            }
        }
    }

    private var safetyNote: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.title3.weight(.black))
                .foregroundStyle(AppPalette.acid)
                .frame(width: 40, height: 40)
                .background(AppPalette.elevatedBase.opacity(0.72), in: .circle)

            VStack(alignment: .leading, spacing: 4) {
                Text("Private by design")
                    .font(.headline.weight(.black))
                    .foregroundStyle(AppPalette.primaryText)
                Text("Nothing is deleted automatically. You review every photo, video, and contact recommendation first.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
        }
        .padding(16)
        .memoryCard(cornerRadius: 26)
    }

    private var horizontalPadding: CGFloat {
        UIDevice.current.userInterfaceIdiom == .pad ? 28 : 22
    }

    private func permissionCard(icon: String, title: String, status: String, message: String, isConnected: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2.weight(.black))
                .foregroundStyle(isConnected ? AppPalette.ink : AppPalette.acid)
                .frame(width: 50, height: 50)
                .background(isConnected ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.acid.opacity(0.18), AppPalette.elevatedBase.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.headline.weight(.black))
                        .foregroundStyle(AppPalette.primaryText)
                    Spacer(minLength: 8)
                    Text(isConnected ? "Connected" : status)
                        .font(.caption2.weight(.black))
                        .foregroundStyle(isConnected ? AppPalette.ink : AppPalette.acid)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(isConnected ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.acid.opacity(0.14), AppPalette.elevatedBase.opacity(0.72)], startPoint: .topLeading, endPoint: .bottomTrailing), in: .capsule)
                }

                Text(message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AppPalette.mutedText)
                    .lineSpacing(2)
            }
        }
        .padding(17)
        .memoryCard(cornerRadius: 28)
    }
}

#Preview {
    PermissionOnboardingView(
        photoAccess: .notDetermined,
        contactAccess: .notDetermined,
        onContinue: {},
        onSkip: {}
    )
}
