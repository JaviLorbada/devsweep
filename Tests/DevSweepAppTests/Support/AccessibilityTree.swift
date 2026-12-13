import AppKit
import SwiftUI

/// A view's accessibility tree as VoiceOver reads it: each element's role,
/// label, value and actions, in order. The view is hosted in a window of
/// its own, kept while the tree is, so its elements can be pressed.
@MainActor
struct AccessibilityTree {
    let root: AccessibilityElement
    private let window: NSWindow

    init(_ view: some View, width: CGFloat, height: CGFloat) {
        precondition(AssistiveClient().isListening, "the application can't be told an assistive app is listening")
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: width, height: height)
        self.window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        self.window.isReleasedWhenClosed = false
        self.window.contentView = host
        host.layoutSubtreeIfNeeded()
        self.root = AccessibilityElement(host)
    }

    /// Every element, depth first: the order VoiceOver reads them.
    var all: [AccessibilityElement] {
        self.root.all
    }
}
