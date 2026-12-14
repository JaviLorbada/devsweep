import SwiftUI

/// The Simulators screen: every simulator and the space its data takes.
///
/// Its content is a view of its own, as on the other listing screens: the
/// snapshots draw it with ImageRenderer, which can't draw the scroll view
/// AppKit backs, and the layout tests measure it.
struct SimulatorsView: View {
    var body: some View {
        ScrollView { SimulatorsContentView() }
    }
}
