#if DEBUG
import AppKit

/// A line for each scroll view showing in the window's content, and how many
/// cut their content's width off.
@MainActor
struct ScrollViewsReport {
    let lines: [String]
    let problems: Int

    init(_ content: NSView) {
        var lines: [String] = []
        var problems = 0
        var scrolls: [NSScrollView] = []
        DebugLaunch.collect(content, into: &scrolls)
        for scroll in scrolls where !scroll.isHidden && scroll.frame.width > 1 {
            guard let document = scroll.documentView else {
                continue
            }

            let clipped = document.frame.width > scroll.contentView.bounds.width + 0.5
            if clipped {
                problems += 1
            }
            let frame = scroll.convert(scroll.bounds, to: nil)
            lines.append(unsafe String(
                format: "scroll %@ at %.0f,%.0f %.0fx%.0f content %.0fx%.0f%@",
                String(describing: type(of: scroll)),
                frame.minX,
                frame.minY,
                frame.width,
                frame.height,
                document.frame.width,
                document.frame.height,
                clipped ? " CLIPPED" : "",
            ))
        }
        self.lines = lines
        self.problems = problems
    }
}
#endif
