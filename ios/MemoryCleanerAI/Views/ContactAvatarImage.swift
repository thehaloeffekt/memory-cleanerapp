import SwiftUI
import UIKit

struct ContactAvatarImage: View {
    let contact: ContactCleanupItem
    let size: CGFloat
    var isHighlighted: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(isHighlighted ? AppPalette.actionGradient : LinearGradient(colors: [AppPalette.acid.opacity(0.22), AppPalette.elevatedBase.opacity(0.88)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: AppPalette.acid.opacity(isHighlighted ? 0.28 : 0.10), radius: max(8, size * 0.22), y: max(4, size * 0.10))

            if let image = contact.contactPhotoImage {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(.circle)
                    .allowsHitTesting(false)
            } else {
                Text(contact.initials.isEmpty ? "?" : contact.initials)
                    .font(.system(size: max(12, size * 0.34), weight: .black, design: .rounded))
                    .foregroundStyle(isHighlighted ? AppPalette.ink : AppPalette.primaryText)
                    .minimumScaleFactor(0.65)
            }
        }
        .frame(width: size, height: size)
        .overlay { Circle().stroke(isHighlighted ? AppPalette.brightStroke.opacity(0.90) : AppPalette.border.opacity(0.58), lineWidth: isHighlighted ? 2 : 1) }
    }
}

private extension ContactCleanupItem {
    var contactPhotoImage: UIImage? {
        guard let contactPhotoData, let image = UIImage(data: contactPhotoData) else { return nil }
        return image
    }
}
