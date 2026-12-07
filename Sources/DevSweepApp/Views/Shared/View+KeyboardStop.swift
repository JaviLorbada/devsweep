import SwiftUI

extension View {
    /// A Tab stop where Space does `space`: once a press, not again as the
    /// key repeats, so holding it can't flip a tick back and forth.
    func keyboardStop(_ isStop: Bool = true, space: @escaping @MainActor () -> Void) -> some View {
        self
            .focusable(isStop)
            .onKeyPress(.space, phases: .down) { _ in
                space()
                return .handled
            }
    }
}
