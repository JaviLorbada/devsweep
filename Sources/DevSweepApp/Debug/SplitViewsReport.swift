#if DEBUG
import AppKit

/// A line for each split view in the window's content, after its items'
/// limits when a split view controller runs it, and how many don't fit.
@MainActor
struct SplitViewsReport {
    let lines: [String]
    let problems: Int

    init(_ content: NSView) {
        let size = content.bounds.size
        var lines: [String] = []
        var problems = 0
        var splits: [NSSplitView] = []
        DebugLaunch.collect(content, into: &splits)
        for (index, split) in splits.enumerated() {
            let frame = split.convert(split.bounds, to: nil)
            let fits = frame.minX >= -0.5 && frame.maxX <= size.width + 0.5 && frame.minY >= -0.5 && frame.maxY <= size
                .height + 0.5
            if !fits {
                problems += 1
            }
            let columns = split.arrangedSubviews
                .map {
                    split.isSubviewCollapsed($0) || $0.isHidden || $0.frame
                        .width < 1 ? "collapsed" : "\(Int($0.frame.width))"
                }
            if let controller = split.delegate as? NSSplitViewController {
                let items = controller.splitViewItems
                    .map { item in
                        unsafe String(
                            format: "%@ min %.0f max %.0f holding %.0f",
                            item.behavior == .sidebar ? "sidebar" : "other",
                            item.minimumThickness,
                            item.maximumThickness,
                            item.holdingPriority.rawValue,
                        )
                    }
                    .joined(separator: "; ")
                lines.append("split \(index) items: " + items)
            }
            lines.append(unsafe String(
                format: "split %d at %.0f,%.0f %.0fx%.0f %@ columns %@",
                index,
                frame.minX,
                frame.minY,
                frame.width,
                frame.height,
                fits ? "fits" : "OVERFLOWS",
                columns.joined(separator: " | "),
            ))
        }
        self.lines = lines
        self.problems = problems
    }
}
#endif
