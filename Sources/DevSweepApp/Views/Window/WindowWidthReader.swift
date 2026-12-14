import AppKit
import SwiftUI

/// Reports the width of the window it sits in, now and whenever it resizes.
struct WindowWidthReader: NSViewRepresentable {
    let onChange: @MainActor (CGFloat) -> Void

    func makeNSView(context: Context) -> ReaderView {
        ReaderView(onChange: self.onChange)
    }

    func updateNSView(_ view: ReaderView, context: Context) {
        view.onChange = self.onChange
    }

    final class ReaderView: NSView {
        var onChange: @MainActor (CGFloat) -> Void
        private var observation: (any NSObjectProtocol)?

        init(onChange: @escaping @MainActor (CGFloat) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) is not used")
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let observation {
                NotificationCenter.default.removeObserver(observation)
            }
            observation = nil
            guard let window = unsafe window else {
                return
            }

            self.observation = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification,
                object: window,
                queue: .main,
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.report()
                }
            }
            self.report()
        }

        private func report() {
            if let width = unsafe window?.frame.width {
                self.onChange(width)
            }
        }
    }
}
