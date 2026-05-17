import SwiftUI

extension View {
    func memoryCard(cornerRadius: CGFloat = 28) -> some View {
        self
            .background(
                .white.opacity(0.08),
                in: .rect(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(AppPalette.stroke, lineWidth: 1)
            }
    }
}
