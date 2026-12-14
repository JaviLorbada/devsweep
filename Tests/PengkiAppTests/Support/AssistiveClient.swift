import AppKit

/// SwiftUI builds a window's accessibility tree only for an assistive app,
/// such as VoiceOver, which says it is listening by setting the
/// application's `AXEnhancedUserInterface`. Nothing in a test process clears
/// it again, so once one test sets it, every view drawn after has the tree.
/// Setting it again changes nothing.
@MainActor
struct AssistiveClient {
    /// Whether the application could be told an assistive app is listening.
    let isListening: Bool

    init() {
        let application = NSApplication.shared
        let setValue = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        guard application.responds(to: setValue) else {
            self.isListening = false
            return
        }

        _ = unsafe application.perform(setValue, with: true, with: "AXEnhancedUserInterface")
        self.isListening = true
    }
}
