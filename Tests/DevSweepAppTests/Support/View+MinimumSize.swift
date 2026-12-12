import AppKit
import SwiftUI
@testable import DevSweepApp

@MainActor
extension View {
    /// The smallest size the view accepts in `app`: what AppKit asks the
    /// window's columns for when it decides how wide and tall they must be.
    func minimumSize(in app: AppCoordinator) -> CGSize {
        NSHostingController(rootView: self.environment(models: app)).sizeThatFits(in: .zero)
    }
}
