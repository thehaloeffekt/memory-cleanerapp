import SwiftUI

struct ContentRevealModifier: ViewModifier {
    @State private var hasAppeared: Bool = false
    let delay: Double

    func body(content: Content) -> some View {
        content
            .opacity(hasAppeared ? 1 : 0)
            .offset(y: hasAppeared ? 0 : 10)
            .task {
                guard !hasAppeared else { return }
                if delay > 0 {
                    try? await Task.sleep(for: .milliseconds(Int(delay * 1000)))
                }
                withAnimation(.smooth(duration: 0.26)) {
                    hasAppeared = true
                }
            }
    }
}

extension View {
    func contentReveal(delay: Double = 0) -> some View {
        modifier(ContentRevealModifier(delay: delay))
    }
}
